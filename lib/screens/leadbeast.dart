import 'package:flutter/material.dart';
import '../motion.dart';
import '../theme.dart';
import '../widgets.dart';

/// LeadBeast: outbound lead generation, from finding people to closing them. Sample data only: this shows how it will look on a phone.
/// Nothing here searches, sends or calls anyone.
class LeadBeastScreen extends StatefulWidget {
  const LeadBeastScreen({super.key});
  @override
  State<LeadBeastScreen> createState() => _LeadBeastScreenState();
}

// ---------------------------------------------------------------------- sample data

const _funnel = <(String, int)>[('Found', 1240), ('Qualified', 410), ('Reached', 286), ('Replied', 52), ('Meetings', 17), ('Closed', 6)];

/// Channel, spent, budget cap (dollars this month).
const _costs = <(String, double, double)>[('Email', 42, 100), ('LinkedIn', 65, 80), ('WhatsApp', 18, 60), ('SMS', 9, 40), ('Calls', 0, 50), ('AI writing', 23, 50)];

const _attention = <(IconData, String, String)>[
  (Icons.mark_email_unread_rounded, '3 replies are waiting for your approval', 'Inbox'),
  (Icons.speed_rounded, 'LinkedIn spend is at 81% of its cap', 'Settings'),
  (Icons.gpp_maybe_rounded, '12 leads cannot be texted: no consent yet', 'Leads'),
  (Icons.trending_down_rounded, 'The "Roofers North" sequence has a low reply rate', 'Outreach'),
];

class _Lead {
  final String company, contact, role;
  final int score;
  final List<String> evidence;
  final Map<String, bool> consent; // channel -> allowed
  const _Lead(this.company, this.contact, this.role, this.score, this.evidence, this.consent);
}

const _leads = <_Lead>[
  _Lead('Northside Roofing', 'Gary Hill', 'Owner', 92, ['No reviews on Google', 'Hiring a sales rep', 'Website has no video'], {'Email': true, 'LinkedIn': true, 'WhatsApp': true, 'SMS': false}),
  _Lead('Pennine Plumbing', 'Sue Walker', 'Director', 84, ['4 reviews, none recent', 'Ran ads last month'], {'Email': true, 'LinkedIn': true, 'WhatsApp': false, 'SMS': false}),
  _Lead('Brightwater Electrical', 'Imran Shah', 'Owner', 71, ['Competitors have video reviews'], {'Email': true, 'LinkedIn': false, 'WhatsApp': false, 'SMS': false}),
  _Lead('Oak & Stone Builders', 'Dan Ford', 'Manager', 58, ['New business, 2 months old'], {'Email': true, 'LinkedIn': true, 'WhatsApp': true, 'SMS': true}),
  _Lead('Clearview Windows', 'Hannah Moss', 'Owner', 43, ['Few signals found'], {'Email': false, 'LinkedIn': false, 'WhatsApp': false, 'SMS': false}),
];

class _Sequence {
  final String name;
  final bool active;
  final List<(String, int)> steps; // channel, day
  final (String, double) a, b; // variant label, reply rate
  const _Sequence(this.name, this.active, this.steps, this.a, this.b);
}

const _sequences = <_Sequence>[
  _Sequence('Roofers North', true, [('Email', 1), ('LinkedIn', 3), ('WhatsApp', 5), ('Call', 8)], ('A: "Your customers are saying great things"', 0.047), ('B: "Put your best reviews to work"', 0.021)),
  _Sequence('Plumbers Midlands', true, [('Email', 1), ('Email', 4), ('SMS', 6)], ('A: Short and direct', 0.058), ('B: With a video link', 0.083)),
  _Sequence('Dentists UK', false, [('LinkedIn', 1), ('Email', 3)], ('A: Question first', 0.034), ('B: Offer first', 0.031)),
];

class _Reply {
  final String from, company, snippet, intent, draft;
  const _Reply(this.from, this.company, this.snippet, this.intent, this.draft);
}

const _replies = <_Reply>[
  _Reply('Gary Hill', 'Northside Roofing', 'This looks interesting. How much is it and how long does it take to set up?', 'Pricing question',
      'Hi Gary, thanks for getting back to me. Plans start at \$49 a month and most businesses are set up in a day. Would a quick 10 minute call on Thursday suit you?'),
  _Reply('Sue Walker', 'Pennine Plumbing', 'Not right now, we are flat out until the new year.', 'Not now', 'No problem at all, Sue. I will check back in January. Good luck with the busy season!'),
  _Reply('Imran Shah', 'Brightwater Electrical', 'Yes please, send me a demo.', 'Interested', 'Great to hear, Imran. Here is a short demo link. If you reply with a good time I will walk you through it live.'),
];

const _stages = ['New', 'Contacted', 'Meeting', 'Proposal', 'Won'];

class _Deal {
  final String company, value;
  int stage;
  _Deal(this.company, this.value, this.stage);
}

const _problems = <(String, int, String, String)>[
  ('Customers cannot tell which tradespeople to trust', 82, 'Video reviews', 'Rising'),
  ('Good reviews are not shown where people look', 61, 'Embeds on your website', 'Rising'),
  ('Asking for reviews feels awkward and gets forgotten', 54, 'Automatic invitations', 'Steady'),
  ('Bad feedback goes public before the owner sees it', 37, 'Private low ratings', 'Rising'),
];

const _connectors = <(String, String, bool)>[
  ('Email sending', 'Where outreach emails are sent from', true),
  ('LinkedIn', 'Connection requests and messages', true),
  ('WhatsApp Business', 'Template messages and replies', false),
  ('SMS', 'Text messages', false),
  ('CRM', 'Where won deals are saved', true),
  ('AI model', 'Writes drafts and scores leads', true),
];

// ---------------------------------------------------------------------- screen

class _LeadBeastScreenState extends State<LeadBeastScreen> {
  static const _tabs = ['Overview', 'Ideal customer', 'Leads', 'Outreach', 'Inbox', 'Deals', 'Market', 'Settings'];
  int tab = 0;

  final Map<int, String> replyState = {}; // index -> approved | dismissed
  final deals = <_Deal>[_Deal('Northside Roofing', '\$588 a year', 2), _Deal('Imran Shah, Brightwater', '\$588 a year', 1), _Deal('Pennine Plumbing', '\$1,788 a year', 3), _Deal('Oak & Stone Builders', '\$588 a year', 0), _Deal('Harbour Plumbing', '\$1,788 a year', 4)];
  final Map<String, bool> connected = {for (final c in _connectors) c.$1: c.$3};
  final Map<String, bool> policy = {'Only contact people who agreed': true, 'No messages at night (8pm to 8am)': true, 'Approve every AI reply before it is sent': true, 'Stop a sequence when someone replies': true};
  final Map<String, double> caps = {for (final c in _costs) c.$1: c.$3};
  final idealText = TextEditingController(text: 'Owner-run roofing, plumbing and electrical firms in the north of England, 2 to 15 staff, with few online reviews.');
  final offerText = TextEditingController(text: 'Put your best customer reviews on your website, in video.');
  String? labResult;

  @override
  void dispose() {
    idealText.dispose();
    offerText.dispose();
    super.dispose();
  }

  void _sampleMsg(String what) => showMsg(context, 'Sample: $what. Nothing is sent from this preview.');

  @override
  Widget build(BuildContext context) {
    final body = switch (tab) {
      0 => _overview(),
      1 => _ideal(),
      2 => _leadsTab(),
      3 => _outreach(),
      4 => _inbox(),
      5 => _dealsTab(),
      6 => _market(),
      _ => _settings(),
    };
    return AppPage(reveal: false, children: [
      const Muted('Find the right businesses, reach them, and close the deal, in one place.').reveal(context, 0),
      const SizedBox(height: 12),
      const InfoBanner('Sample data. This shows how LeadBeast will look. Nothing is searched, sent or called from here.', icon: Icons.science_outlined).reveal(context, 1),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (var i = 0; i < _tabs.length; i++) Padding(padding: const EdgeInsets.only(right: 8), child: AppChip(_tabs[i], active: tab == i, onTap: () => setState(() => tab = i))),
        ]),
      ),
      const SizedBox(height: 14),
      body,
      const SizedBox(height: 80),
    ]);
  }

  // ------------------------------------------------------------------ Overview
  Widget _overview() {
    final top = _funnel.first.$2;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const H2('Funnel'),
      const SizedBox(height: 10),
      AppCard(
        child: Column(children: [
          for (var i = 0; i < _funnel.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(width: 78, child: Text(_funnel[i].$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                Expanded(
                  child: Stack(children: [
                    Container(height: 22, decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(8))),
                    FractionallySizedBox(
                      widthFactor: (_funnel[i].$2 / top).clamp(0.04, 1.0),
                      child: Container(height: 22, decoration: BoxDecoration(color: C.primary.withValues(alpha: 1 - i * 0.12), borderRadius: BorderRadius.circular(8))),
                    ),
                  ]),
                ),
                SizedBox(width: 54, child: Text('${_funnel[i].$2}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
              ]),
            ),
        ]),
      ),
      const SectionHeader('Cost guard'),
      AppCard(
        child: Column(children: [
          for (final c in _costs)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Row(children: [
                  Expanded(child: Text(c.$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))),
                  Text('\$${c.$2.toStringAsFixed(0)} of \$${c.$3.toStringAsFixed(0)}', style: TextStyle(fontSize: 12.5, color: c.$2 / c.$3 > 0.8 ? C.rec : C.muted, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 5),
                ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: c.$2 / c.$3, minHeight: 7, backgroundColor: C.surface2, color: c.$2 / c.$3 > 0.8 ? C.rec : C.primary)),
              ]),
            ),
          const SizedBox(height: 4),
          const Muted('Each channel stops when it reaches its cap for the month.', size: 12),
        ]),
      ),
      const SectionHeader('Needs attention'),
      for (final a in _attention)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            onTap: () => setState(() => tab = _tabs.indexOf(a.$3)),
            child: Row(children: [
              GlossIcon(a.$1, C.amber, size: 38),
              const SizedBox(width: 12),
              Expanded(child: Text(a.$2, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, height: 1.3))),
              Icon(Icons.chevron_right_rounded, color: C.muted),
            ]),
          ),
        ),
    ]);
  }

  // ------------------------------------------------------------------ Ideal customer
  Widget _ideal() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H2('Who is your ideal customer?'),
        const SizedBox(height: 6),
        const Muted('Describe them in your own words, or say it out loud.', size: 13),
        const SizedBox(height: 12),
        Field('Ideal customer', controller: idealText, lines: 4),
        Row(children: [
          Expanded(child: AppButton('Speak it', icon: Icons.mic_rounded, small: true, style: BtnStyle.ghost, onTap: () => _sampleMsg('voice input is not connected'))),
          const SizedBox(width: 10),
          Expanded(child: AppButton('Build profile', icon: Icons.auto_awesome_rounded, small: true, onTap: () => _sampleMsg('the profile below is an example'))),
        ]),
        const SectionHeader('Your profile'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _profileRow('Industry', ['Roofing', 'Plumbing', 'Electrical']),
            _profileRow('Size', ['2 to 15 staff']),
            _profileRow('Where', ['North of England']),
            _profileRow('Signals', ['Few online reviews', 'Hiring', 'Runs ads']),
          ]),
        ),
        const SectionHeader('Launch Lab'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Muted('Try one offer on a small group before you use it in a sequence.', size: 13),
            const SizedBox(height: 10),
            Field('The offer', controller: offerText, lines: 2),
            AppButton('Test this offer', icon: Icons.science_rounded, small: true, onTap: () => setState(() => labResult = 'Tested on 40 leads in the sample: about 5% would reply, 2 meetings expected. Best message: B.')),
            if (labResult != null) ...[
              const SizedBox(height: 12),
              InfoBanner(labResult!, icon: Icons.insights_rounded),
            ],
          ]),
        ),
      ]);

  Widget _profileRow(String label, List<String> chips) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Muted(label, size: 12),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final c in chips) _pill(c, C.primary)]),
        ]),
      );

  Widget _pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
      );

  // ------------------------------------------------------------------ Leads
  Widget _leadsTab() => Column(children: [
        const Muted('Scored from evidence we found. A channel is open only when the person agreed to it.', size: 13),
        const SizedBox(height: 12),
        for (final l in _leads)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              onTap: () => _leadSheet(l),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  _scoreBadge(l.score),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.company, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                      Muted('${l.contact} · ${l.role}', size: 12.5),
                    ]),
                  ),
                ]),
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final e in l.consent.entries) _channelPill(e.key, e.value),
                ]),
              ]),
            ),
          ),
      ]);

  Widget _scoreBadge(int score) {
    final color = score >= 80 ? C.green : score >= 60 ? C.amber : C.muted;
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: 3)),
      child: Text('$score', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color)),
    );
  }

  Widget _channelPill(String channel, bool open) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: (open ? C.green : C.muted).withValues(alpha: 0.13), borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(open ? Icons.check_rounded : Icons.lock_rounded, size: 12, color: open ? C.green : C.muted),
          const SizedBox(width: 4),
          Text(channel, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: open ? C.green : C.muted)),
        ]),
      );

  void _leadSheet(_Lead l) => showSheet(
        context,
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [_scoreBadge(l.score), const SizedBox(width: 12), Expanded(child: H2(l.company))]),
          const SizedBox(height: 6),
          Muted('${l.contact} · ${l.role}', size: 13),
          const SizedBox(height: 14),
          const Text('Why this score', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final e in l.evidence)
            Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(children: [Icon(Icons.check_circle_rounded, size: 16, color: C.green), const SizedBox(width: 8), Expanded(child: Text(e))])),
          const SizedBox(height: 10),
          const Text('Channels', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final e in l.consent.entries) _channelPill(e.key, e.value)]),
          const SizedBox(height: 6),
          const Muted('A locked channel is closed until the person agrees to it.', size: 12),
        ]),
      );

  // ------------------------------------------------------------------ Outreach
  Widget _outreach() => Column(children: [
        for (final s in _sequences)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                  _pill(s.active ? 'Active' : 'Paused', s.active ? C.green : C.muted),
                ]),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (var i = 0; i < s.steps.length; i++) ...[
                      if (i > 0) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_forward_rounded, size: 14, color: C.muted)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(12)),
                        child: Column(children: [
                          Text(s.steps[i].$1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          Muted('Day ${s.steps[i].$2}', size: 11),
                        ]),
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: 12),
                const Text('A/B test', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 6),
                _variant(s.a, s.a.$2 >= s.b.$2),
                _variant(s.b, s.b.$2 > s.a.$2),
              ]),
            ),
          ),
      ]);

  Widget _variant((String, double) v, bool winner) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: Text(v.$1, style: const TextStyle(fontSize: 13, height: 1.3))),
          const SizedBox(width: 8),
          Text('${(v.$2 * 100).toStringAsFixed(1)}%', style: TextStyle(fontWeight: FontWeight.w800, color: winner ? C.green : C.muted)),
          if (winner) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.emoji_events_rounded, size: 16, color: C.amber)),
        ]),
      );

  // ------------------------------------------------------------------ Inbox
  Widget _inbox() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Muted('We read each reply and write a draft. Nothing goes out until you approve it.', size: 13),
        const SizedBox(height: 12),
        for (var i = 0; i < _replies.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Avatar(_replies[i].from, size: 38),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_replies[i].from, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      Muted(_replies[i].company, size: 12),
                    ]),
                  ),
                  _pill(_replies[i].intent, _intentColor(_replies[i].intent)),
                ]),
                const SizedBox(height: 10),
                Text(_replies[i].snippet, style: TextStyle(color: C.muted, fontSize: 14, height: 1.4)),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(14)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Icon(Icons.auto_awesome_rounded, size: 14, color: C.primary), const SizedBox(width: 6), Text('AI draft', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: C.primary))]),
                    const SizedBox(height: 6),
                    Text(_replies[i].draft, style: const TextStyle(fontSize: 14, height: 1.4)),
                  ]),
                ),
                const SizedBox(height: 12),
                if (replyState[i] == null)
                  Row(children: [
                    Expanded(child: AppButton('Approve and send', icon: Icons.check_rounded, small: true, onTap: () {
                      setState(() => replyState[i] = 'approved');
                      _sampleMsg('the reply is marked approved');
                    })),
                    const SizedBox(width: 8),
                    Expanded(child: AppButton('Dismiss', small: true, style: BtnStyle.ghost, onTap: () => setState(() => replyState[i] = 'dismissed'))),
                  ])
                else
                  Row(children: [
                    Icon(replyState[i] == 'approved' ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 18, color: replyState[i] == 'approved' ? C.green : C.muted),
                    const SizedBox(width: 8),
                    Text(replyState[i] == 'approved' ? 'Approved (sample, nothing sent)' : 'Dismissed', style: TextStyle(fontWeight: FontWeight.w700, color: replyState[i] == 'approved' ? C.green : C.muted)),
                  ]),
              ]),
            ),
          ),
      ]);

  Color _intentColor(String intent) => switch (intent) {
        'Interested' => C.green,
        'Pricing question' => C.primary,
        'Not now' => C.amber,
        _ => C.muted,
      };

  // ------------------------------------------------------------------ Deals
  Widget _dealsTab() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Muted('Tap a deal to move it to the next stage.', size: 13),
        const SizedBox(height: 10),
        SizedBox(
          height: 430,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _stages.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, s) {
              final inStage = deals.where((d) => d.stage == s).toList();
              return Container(
                width: 190,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(18)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(_stages[s], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    const Spacer(),
                    _pill('${inStage.length}', s == 4 ? C.green : C.primary),
                  ]),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView(children: [
                      for (final d in inStage)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            onTap: s == 4 ? null : () => setState(() => d.stage = s + 1),
                            padding: const EdgeInsets.all(12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(d.company, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                              const SizedBox(height: 3),
                              Muted(d.value, size: 12),
                              if (s < 4) ...[const SizedBox(height: 6), Row(children: [Icon(Icons.arrow_forward_rounded, size: 13, color: C.primary), const SizedBox(width: 4), Text('Move to ${_stages[s + 1]}', style: TextStyle(fontSize: 11.5, color: C.primary, fontWeight: FontWeight.w700))])],
                            ]),
                          ),
                        ),
                    ]),
                  ),
                ]),
              );
            },
          ),
        ),
        const SectionHeader('Customers to grow'),
        AppCard(
          child: Column(children: [
            for (final c in [('Harbour Plumbing', 'Standard plan', 'Could move to Pro for embeds'), ('Summit Fitness', 'Pro plan', 'Could add Marketing email')])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Avatar(c.$1, size: 36),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.$1, style: const TextStyle(fontWeight: FontWeight.w700)), Muted('${c.$2} · ${c.$3}', size: 12)])),
                ]),
              ),
          ]),
        ),
      ]);

  // ------------------------------------------------------------------ Market intelligence
  Widget _market() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Muted('The problems businesses in your market talk about, and which of your services answers each one.', size: 13),
        const SizedBox(height: 12),
        for (final p in _problems)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.$1, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, height: 1.3)),
                const SizedBox(height: 8),
                Row(children: [
                  Icon(Icons.forum_rounded, size: 15, color: C.muted),
                  const SizedBox(width: 6),
                  Muted('${p.$2} mentions this month', size: 12.5),
                  const SizedBox(width: 10),
                  _pill(p.$4, p.$4 == 'Rising' ? C.rec : C.muted),
                ]),
                const SizedBox(height: 10),
                Row(children: [Icon(Icons.arrow_forward_rounded, size: 15, color: C.primary), const SizedBox(width: 6), const Muted('Solved by', size: 12.5), const SizedBox(width: 8), _pill(p.$3, C.green)]),
              ]),
            ),
          ),
      ]);

  // ------------------------------------------------------------------ Connectors, costs and policy
  Widget _settings() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H2('Connectors'),
        const SizedBox(height: 10),
        AppCard(
          child: Column(children: [
            for (var i = 0; i < _connectors.length; i++) ...[
              if (i > 0) Divider(color: C.border),
              SwitchTile(_connectors[i].$1, connected[_connectors[i].$1]!, (v) => setState(() => connected[_connectors[i].$1] = v), subtitle: _connectors[i].$2),
            ],
          ]),
        ),
        const SectionHeader('Monthly budget caps'),
        AppCard(
          child: Column(children: [
            for (final c in _costs)
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(c.$1, style: const TextStyle(fontWeight: FontWeight.w600))),
                  Text('\$${caps[c.$1]!.round()}', style: TextStyle(fontWeight: FontWeight.w800, color: C.primary)),
                ]),
                Slider(value: caps[c.$1]!, min: 0, max: 300, divisions: 30, activeColor: C.primary, onChanged: (v) => setState(() => caps[c.$1] = v)),
              ]),
          ]),
        ),
        const SectionHeader('Policy'),
        AppCard(
          child: Column(children: [
            for (final e in policy.entries.indexed) ...[
              if (e.$1 > 0) Divider(color: C.border),
              SwitchTile(e.$2.key, e.$2.value, (v) => setState(() => policy[e.$2.key] = v)),
            ],
          ]),
        ),
      ]);
}
