import 'package:flutter/material.dart';
import '../async_view.dart';
import '../models.dart';
import '../repo.dart';
import '../media_data.dart';
import '../theme.dart';
import '../widgets.dart';

class AutomationsScreen extends StatelessWidget {
  const AutomationsScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncView<AutomationSettings>(
        load: repo.automations,
        skeletonCards: 3,
        builder: (context, s, refresh) => _AutomationsBody(settings: s),
      );
}

class _AutomationsBody extends StatefulWidget {
  final AutomationSettings settings;
  const _AutomationsBody({required this.settings});
  @override
  State<_AutomationsBody> createState() => _AutomationsBodyState();
}

class _AutomationsBodyState extends State<_AutomationsBody> {
  late final AutomationSettings s = widget.settings;
  late final TextEditingController reply = TextEditingController(text: s.leadReplyText);
  late Future<List<AutomationLogEntry>> log = repo.automationLog();
  bool saving = false;
  bool dirty = false;

  @override
  void dispose() {
    reply.dispose();
    super.dispose();
  }

  static const channels = [('sms_email', 'SMS + Email'), ('sms', 'SMS only'), ('email', 'Email only'), ('whatsapp', 'WhatsApp')];

  void _change(VoidCallback f) => setState(() {
        f();
        dirty = true;
      });

  Future<void> _save() async {
    setState(() => saving = true);
    try {
      await repo.saveAutomations(s);
      if (mounted) {
        setState(() => dirty = false);
        showMsg(context, 'Automations saved');
        mediaRevision.value++; // Home reloads, so "Set your reminders" on the checklist ticks
        setState(() => log = repo.automationLog());
      }
    } catch (_) {
      if (mounted) showMsg(context, "Couldn't save. Check your connection and try again.");
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  /// On the live site only the reminders can be changed for now, so everything else is shown greyed out.
  Widget _soon(Widget child) => s.liveLimited ? Opacity(opacity: 0.5, child: IgnorePointer(child: child)) : child;

  @override
  Widget build(BuildContext context) => AppPage(children: [
        const Muted('Let ViewRec do the asking at the right moment, so you never forget.'),
        const SizedBox(height: 14),
        if (s.liveLimited) ...[
          const InfoBanner('On the live site only reminders can be changed for now. The other options are coming soon.', icon: Icons.lock_clock_rounded),
          const SizedBox(height: 14),
        ],
        const InfoBanner('Invitations only go out between 8am and 8pm where your business is, and never to the same person twice in six months.'),
        const SizedBox(height: 16),
        _soon(AppCard(
          child: Column(children: [
            SwitchTile('Ask after every completed job', s.requestAfterJob, (v) => _change(() => s.requestAfterJob = v), subtitle: 'Send an invitation when a job is marked complete'),
            Divider(color: C.border),
            SwitchTile('Auto-invite approved customers', s.autoInvite, (v) => _change(() => s.autoInvite = v), subtitle: 'Skip the manual send step'),
            Divider(color: C.border),
            SwitchTile('Thank-you message', s.thankYou, (v) => _change(() => s.thankYou = v), subtitle: 'Sent as soon as a video arrives'),
          ]),
        )),
        const SectionHeader('Reminders'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchTile('Send reminders', s.reminders, (v) => _change(() => s.reminders = v)),
            if (s.reminders) ...[
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Number of reminders', style: TextStyle(fontWeight: FontWeight.w600)),
                Text('${s.reminderCount}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
              ]),
              Slider(value: s.reminderCount.toDouble(), min: 1, max: 5, divisions: 4, activeColor: C.primary, onChanged: (v) => _change(() => s.reminderCount = v.round())),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Days between reminders', style: TextStyle(fontWeight: FontWeight.w600)),
                Text('${s.gapDays}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
              ]),
              Slider(value: s.gapDays.toDouble(), min: 1, max: 10, divisions: 9, activeColor: C.primary, onChanged: (v) => _change(() => s.gapDays = v.round())),
              const Muted('Standard plans send one reminder after 3 days. Pro lets you choose up to 5.', size: 12.5),
            ],
          ]),
        ),
        const SectionHeader('How we reach them'),
        _soon(AppCard(
          child: Column(children: [
            for (final c in channels)
              InkWell(
                onTap: () => _change(() => s.channel = c.$1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Icon(s.channel == c.$1 ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: s.channel == c.$1 ? C.primary : C.muted, size: 20),
                    const SizedBox(width: 12),
                    Text(c.$2, style: const TextStyle(fontSize: 15)),
                  ]),
                ),
              ),
          ]),
        )),
        const SectionHeader('Publishing'),
        _soon(AppCard(
          child: Column(children: [
            SwitchTile('Auto-publish approved videos', s.autoPublish, (v) => _change(() => s.autoPublish = v), subtitle: 'Off by default - you choose each one'),
            Divider(color: C.border),
            SwitchTile('Polite hours only', s.politeHours, (v) => _change(() => s.politeHours = v), subtitle: '8am to 8pm in your timezone'),
          ]),
        )),
        if (s.supportsExtras) ...[
        const SectionHeader('Smart timing'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Expanded(child: Text('Wait before inviting after a job', style: TextStyle(fontWeight: FontWeight.w600))),
              Text(s.sendAfterHours == 0 ? 'Straight away' : '${s.sendAfterHours} ${s.sendAfterHours == 1 ? 'hour' : 'hours'}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
            ]),
            Slider(value: s.sendAfterHours.toDouble().clamp(0, 48), min: 0, max: 48, divisions: 48, activeColor: C.primary, onChanged: (v) => _change(() => s.sendAfterHours = v.round())),
            const Muted('A customer is happiest right after the work, but not the second you leave. Two hours is a good start.', size: 12.5),
          ]),
        ),
        const SectionHeader('Follow-ups'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchTile('Nudge people who have not recorded', s.followUpUnrecorded, (v) => _change(() => s.followUpUnrecorded = v), subtitle: '"Need a hand? It takes two minutes." Needs reminders switched on.'),
            if (s.followUpUnrecorded) ...[
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Nudge after', style: TextStyle(fontWeight: FontWeight.w600)),
                Text('${s.followUpHours} ${s.followUpHours == 1 ? 'hour' : 'hours'}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
              ]),
              Slider(value: s.followUpHours.toDouble().clamp(1, 72), min: 1, max: 72, divisions: 71, activeColor: C.primary, onChanged: (v) => _change(() => s.followUpHours = v.round())),
            ],
          ]),
        ),
        const SectionHeader('Protect your reputation'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchTile('Keep low ratings private', s.lowRatingPrivate, (v) => _change(() => s.lowRatingPrivate = v), subtitle: 'You are told straight away, and it is never offered for your website, social media or marketing.'),
            if (s.lowRatingPrivate) ...[
              const SizedBox(height: 10),
              const Text('Keep private when the rating is', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final n in [1, 2, 3]) AppChip(n == 1 ? '1 star' : '$n stars or fewer', active: s.lowRatingMax == n, onTap: () => _change(() => s.lowRatingMax = n)),
              ]),
            ],
          ]),
        ),
        const SectionHeader('New requests'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchTile('Reply to new requests straight away', s.leadAutoReply, (v) => _change(() => s.leadAutoReply = v), subtitle: 'Whoever asks for your work hears back in seconds, even at night.'),
            if (s.leadAutoReply) ...[
              const SizedBox(height: 10),
              Field('The reply they get', controller: reply, lines: 3, onChanged: (v) => _change(() => s.leadReplyText = v)),
            ],
          ]),
        ),
        const SectionHeader('Your week'),
        AppCard(
          child: SwitchTile('Weekly summary', s.weeklySummary, (v) => _change(() => s.weeklySummary = v), subtitle: 'One short note a week: who was invited, who was followed up, what came back.'),
        ),
        const SectionHeader('Recent activity'),
        AppCard(
          child: FutureBuilder<List<AutomationLogEntry>>(
            future: log,
            builder: (context, snap) {
              final items = snap.data;
              if (items == null) return const Muted('Loading...', size: 13);
              if (items.isEmpty) return const Muted('Nothing yet. When an automation does something for you, it shows here.', size: 13);
              return Column(children: [
                for (var i = 0; i < items.length && i < 8; i++) ...[
                  if (i > 0) Divider(color: C.border, height: 18),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(_logIcon(items[i].kind), size: 18, color: C.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(items[i].text, style: const TextStyle(fontSize: 13.5, height: 1.35))),
                    const SizedBox(width: 8),
                    Muted(items[i].when, size: 12),
                  ]),
                ],
              ]);
            },
          ),
        ),
        ],
        const SizedBox(height: 20),
        AppButton(saving ? 'Saving…' : 'Save automations', icon: saving ? null : Icons.check_rounded, onTap: (saving || !dirty) ? null : _save),
        const SizedBox(height: 80),
      ]);
}

IconData _logIcon(String kind) => switch (kind) {
      'invite' => Icons.send_rounded,
      'follow_up' => Icons.notifications_active_rounded,
      'lead_reply' => Icons.reply_rounded,
      'low_rating' => Icons.shield_rounded,
      'weekly_summary' => Icons.insights_rounded,
      _ => Icons.bolt_rounded,
    };
