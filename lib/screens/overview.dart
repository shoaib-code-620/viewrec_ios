import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/services.dart';
import '../icons.dart';
import '../async_view.dart';
import '../data.dart';
import '../models.dart';
import '../motion.dart';
import '../repo.dart';
import '../shell.dart';
import '../theme.dart';
import 'testimonial_player.dart';
import '../widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../entitlement.dart';
import '../guide.dart';
import '../media_data.dart';
import 'home_hero.dart';
import 'insights.dart';
import 'settings_extra.dart';
import 'invitations.dart';
import 'media.dart' show StoriesRow;
import 'invite_composer.dart';
import 'record.dart';
import 'video_detail.dart';

class OverviewScreen extends StatelessWidget {
  final ShellState shell;
  const OverviewScreen({super.key, required this.shell});

  Future<(OverviewStats, List<Video>, List<StoryGroup>, InsightsData?)> _load() async {
    final stats = await repo.overview();
    final videos = await repo.videos();
    // The trend in the blue card is a bonus too: without it the card still shows.
    final insights = await repo.insights().then<InsightsData?>((v) => v).catchError((_) => null);
    // Stories are a bonus on Home: if they fail to load, the rest of the page still shows.
    final stories = await repo.stories().catchError((_) => <StoryGroup>[]);
    return (stats, videos, stories, insights);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: mediaRevision,
        builder: (context, rev, _) => AsyncView<(OverviewStats, List<Video>, List<StoryGroup>, InsightsData?)>(
          key: ValueKey(rev),
          load: _load,
          builder: (context, data, refresh) => RefreshIndicator(
            color: C.primary,
            onRefresh: refresh,
            child: _body(context, data.$1, data.$2, data.$3, data.$4),
          ),
        ),
      );

  Widget _body(BuildContext context, OverviewStats s, List<Video> videos, List<StoryGroup> stories, InsightsData? insights) {
    var n = 0;
    return AppPage(reveal: false, children: [
      if (stories.isNotEmpty) ...[
        StoriesRow(stories: stories),
        const SizedBox(height: 6),
      ],
      EntitlementBanner(onBilling: () => shell.goTo(9)),
      Padding(padding: const EdgeInsets.only(left: 4, bottom: 12), child: Text(_message(s), style: TextStyle(fontSize: 15, height: 1.4, color: C.muted, fontWeight: FontWeight.w600))),
      HomeHero(shell: shell, analytics: _hero(context, s, insights)).reveal(context, n++),
      const SizedBox(height: 18),
      _quickActions(context, s.videoLink).reveal(context, n++),
      const SizedBox(height: 18),
      AppButton('Send custom invitation', icon: PIconsBold.paperPlaneTilt, onTap: () => shell.push(const InviteComposerScreen())).reveal(context, n++),
      if (videos.isNotEmpty) ...[
        SectionHeader('Latest testimonials', action: 'See all', onAction: () => shell.goTo(1)).reveal(context, n++),
        SizedBox(
          height: 226,
          child: ListView.separated(
            clipBehavior: Clip.none,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: videos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => _StoryCard(video: videos[i], onTap: () => shell.push(VideoDetailScreen(video: videos[i]))).reveal(context, n + i, 0.12),
          ),
        ),
      ],
      const SizedBox(height: 22),
      Row(children: [
        Expanded(child: _metric(context, PIconsFill.clock, 'Waiting', s.waiting.toDouble(), C.amber, () => shell.goTo(1))),
        const SizedBox(width: 10),
        Expanded(child: _metric(context, PIconsFill.paperPlaneTilt, 'Invites sent', s.invitesSent.toDouble(), C.blue, () => shell.push(const SubPageShell(title: 'Invitations sent', child: InvitationsScreen())))),
        const SizedBox(width: 10),
        Expanded(child: _metric(context, PIconsFill.users, 'To ask', s.customers.toDouble(), C.green, () => shell.goTo(3))),
      ]).reveal(context, n++),
      _checklist(context, s).reveal(context, n++),
      const SizedBox(height: 14),
      AppCard(
        onTap: () => shell.push(const InsightsScreen()),
        child: Row(children: [
          GlossIcon(PIconsFill.chartLineUp, C.primary, size: 48),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Insights', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              SizedBox(height: 2),
              Muted('Views, plays and how many customers reply', size: 12.5),
            ]),
          ),
          Icon(PIconsBold.caretRight, color: C.muted, size: 16),
        ]),
      ).reveal(context, n++),
    ]);
  }

  /// "Good morning. 2 testimonials are waiting for you." Says what needs attention today.
  String _message(OverviewStats s) {
    final h = DateTime.now().hour;
    final greeting = h < 5 ? 'Good night' : h < 12 ? 'Good morning' : h < 18 ? 'Good afternoon' : 'Good evening';
    final what = s.waiting > 0 ? '${s.waiting} ${s.waiting == 1 ? 'testimonial is' : 'testimonials are'} waiting for your approval.' : 'You are all caught up.';
    return '$greeting. $what';
  }

  // ---------- hero ----------
  /// Change in views this week against last week, or null when there is not enough to compare.
  int? _trend(InsightsData? d) {
    if (d == null || d.weeklyViews.length < 2) return null;
    final prev = d.weeklyViews[d.weeklyViews.length - 2];
    if (prev <= 0) return null;
    return ((d.weeklyViews.last - prev) * 100 / prev).round();
  }

  Widget _hero(BuildContext context, OverviewStats s, InsightsData? insights) {
    final trend = _trend(insights);
    void reviews() => shell.goTo(1);
    void details() => shell.push(const InsightsScreen());
    return ClipRRect(
        borderRadius: BorderRadius.circular(36),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: C.gradBlueDeep, stops: [0, 0.55, 1]),
            boxShadow: [BoxShadow(color: C.primary.withValues(alpha: C.dark ? 0.35 : 0.3), blurRadius: 36, offset: const Offset(0, 16))],
          ),
          child: Stack(children: [
            const Positioned.fill(child: PlayPattern()),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Pressable(
                      key: const ValueKey('hero_videos'),
                      onTap: reviews,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(PIconsBold.videoCamera, size: 13, color: Colors.white),
                          const SizedBox(width: 6),
                          Flexible(child: Text(s.waiting > 0 ? '${s.waiting} waiting for you' : 'All videos', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white))),
                          const SizedBox(width: 4),
                          const Icon(PIconsBold.caretRight, size: 11, color: Colors.white),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Spacer(),
                  if (trend != null)
                    Pressable(
                      key: const ValueKey('hero_trend'),
                      onTap: details,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(color: (trend >= 0 ? const Color(0xFF1FC9A4) : const Color(0xFFFF6B5E)).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(999)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(trend >= 0 ? PIconsBold.trendUp : Icons.trending_down_rounded, size: 13, color: trend >= 0 ? const Color(0xFF5BE8C6) : const Color(0xFFFFB3AB)),
                          const SizedBox(width: 4),
                          Text('${trend >= 0 ? '+' : ''}$trend% views this week', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: trend >= 0 ? const Color(0xFF5BE8C6) : const Color(0xFFFFB3AB))),
                        ]),
                      ),
                    ),
                ]),
                const SizedBox(height: 18),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Pressable(
                      key: const ValueKey('hero_count'),
                      onTap: reviews,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      CountUp(s.testimonials, style: const TextStyle(fontSize: 60, fontWeight: FontWeight.w800, letterSpacing: -3, height: 1, color: Colors.white)),
                      const SizedBox(height: 6),
                      Text('testimonials collected', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.8))),
                    ]),
                    ),
                  ),
                  Pressable(
                    key: const ValueKey('hero_rating'),
                    onTap: reviews,
                    child: AnimatedRing(
                      progress: s.averageRating / 5,
                      size: 78,
                      stroke: 8,
                      color: Colors.white,
                      track: Colors.white.withValues(alpha: 0.2),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        CountUp(s.averageRating, decimals: 1, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white, height: 1.05)),
                        Icon(PIconsFill.star, size: 11, color: Colors.white.withValues(alpha: 0.9)),
                      ]),
                    ),
                  ),
                ]),
                const SizedBox(height: 20),
                Pressable(
                  key: const ValueKey('hero_chart'),
                  onTap: details,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Sparkline(values: insights != null && insights.weeklyViews.length > 1 ? [for (final v in insights.weeklyViews) v] : [2, 3, 3, 5, 4, 6, 5, s.testimonials + 1], color: Colors.white, height: 72),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(child: Text(insights != null ? 'Views, last ${insights.weeklyViews.length} weeks' : 'Last 8 weeks', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.7)))),
                      Text('See details', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white.withValues(alpha: 0.95))),
                      const SizedBox(width: 3),
                      Icon(PIconsBold.caretRight, size: 11, color: Colors.white.withValues(alpha: 0.95)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 11, 6, 11),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Icon(PIconsRegular.link, size: 16, color: Colors.white.withValues(alpha: 0.8)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        key: const ValueKey('hero_link'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => showVideoLinkSheet(context),
                        child: Text(s.videoLink, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.95))),
                      ),
                    ),
                    Pressable(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: s.videoLink));
                        showMsg(context, 'Link copied');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11)),
                        child: const Text('Copy', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0847A0))),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      );
  }

  // ---------- quick actions ----------
  Widget _quickActions(BuildContext context, String link) {
    final items = <(IconData, String, Color, VoidCallback)>[
      (PIconsFill.chatText, 'SMS', const Color(0xFF3E94F5), () => shareVideoLink(context, 'sms', link: link)),
      (PIconsFill.envelopeSimple, 'Email', const Color(0xFFFFC21A), () => shareVideoLink(context, 'email', link: link)),
      (PIconsFill.whatsappLogo, 'WhatsApp', const Color(0xFF1FC9A4), () => shareVideoLink(context, 'whatsapp', link: link)),
      (PIconsFill.qrCode, 'QR', const Color(0xFF1FC9A4), () => shell.goTo(6)),
      (PIconsFill.playCircle, 'Preview', C.rec, () => shell.push(const RecordScreen())),
    ];
    return _QuickActions(items: items);
  }

  // ---------- compact metric ----------
  Widget _metric(BuildContext context, IconData icon, String label, double value, Color color, VoidCallback onTap) => Pressable(
        onTap: onTap,
        scale: 0.96,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(rLg), border: Border.all(color: C.border), boxShadow: C.shadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GlossIcon(icon, color, size: 34),
            const SizedBox(height: 12),
            CountUp(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -1, height: 1)),
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  // ---------- checklist ----------
  Widget _checklist(BuildContext context, OverviewStats s) {
    // In the order the work really happens: set up, add customers, collect, approve, share.
    // (label, done, section to open)
    final tasks = <(String, bool, int)>[
      ('Set up your business profile', true, 10),
      ('Add your logo', s.hasLogo, 10),
      ('Get your business verified', s.verified, 19),
      ('Connect an account', s.linkedAccounts > 0, 8),
      ('Add a card for after your trial', s.hasCard, 9),
      ('Add your customers', s.customers > 0, 3),
      ('Make a group of customers', s.hasGroup, 3),
      ('Set your reminders', s.remindersSet, 5),
      ('Send your first invitations', s.invitesSent > 0, 3),
      ('Collect your first testimonial', s.testimonials > 0, 1),
      ('Approve your first testimonial', s.approved > 0, 1),
      ('Publish your first video', s.published > 0, 7),
      ('Put your reviews on your website', s.embeds > 0, 23),
    ];
    if (tasks.every((t) => t.$2)) return const _AllSetCard();
    return Padding(padding: const EdgeInsets.only(top: 14), child: _ChecklistCard(tasks: tasks, onOpen: shell.goTo));
  }
}

/// Shown once when every step is done, then it goes away for good.
class _AllSetCard extends StatelessWidget {
  const _AllSetCard();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: GuideStore.revision,
        builder: (context, _, __) => GuideStore.setupDoneSeen
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 14),
                child: AppCard(
                  key: const ValueKey('all_set'),
                  child: Row(children: [
                    CircleAvatar(radius: 24, backgroundColor: C.green, child: const Icon(Icons.check_rounded, color: Colors.white, size: 28)),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('You are all set', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                        SizedBox(height: 2),
                        Muted('Every setup step is done. New testimonials will show here.', size: 12.5),
                      ]),
                    ),
                    TextButton(onPressed: GuideStore.setupDoneShown, child: Text('Done', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800))),
                  ]),
                ),
              ),
      );
}

/// Get started: the steps of the real workflow with a progress ring. It shows the next few steps, and all of them on request.
class _ChecklistCard extends StatefulWidget {
  final List<(String, bool, int)> tasks;
  final void Function(int) onOpen;
  const _ChecklistCard({required this.tasks, required this.onOpen});
  @override
  State<_ChecklistCard> createState() => _ChecklistCardState();
}

class _ChecklistCardState extends State<_ChecklistCard> {
  bool all = false;
  static const _next = 4;

  @override
  Widget build(BuildContext context) {
    final tasks = widget.tasks;
    final done = tasks.where((t) => t.$2).length;
    // Collapsed: the next few steps still to do, so the card stays short as the list grows.
    final pending = tasks.where((t) => !t.$2).toList();
    final shown = all ? tasks : pending.take(_next).toList();
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          AnimatedRing(
            progress: done / tasks.length,
            size: 52,
            stroke: 6,
            color: C.primary,
            track: C.surface2,
            child: Text('$done/${tasks.length}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Get started', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              SizedBox(height: 2),
              Muted('Finish setup to get more videos', size: 12.5),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        AnimatedSize(
          duration: kMed,
          curve: kCurve,
          alignment: Alignment.topCenter,
          child: Column(children: [
            for (final t in shown)
              InkWell(
                key: ValueKey('check_${t.$1}'),
                onTap: t.$2 ? null : () => widget.onOpen(t.$3),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    AnimatedSwitcher(
                      duration: kMed,
                      transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: c),
                      child: Icon(t.$2 ? PIconsFill.checkCircle : PIconsRegular.circle, key: ValueKey(t.$2), size: 22, color: t.$2 ? C.green : C.muted),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(t.$1,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: t.$2 ? C.muted : C.text, decoration: t.$2 ? TextDecoration.lineThrough : null)),
                    ),
                    if (!t.$2) Icon(PIconsBold.caretRight, size: 14, color: C.muted),
                  ]),
                ),
              ),
          ]),
        ),
        Row(children: [
          if (tasks.length > _next)
            GestureDetector(
              key: const ValueKey('check_toggle'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => all = !all),
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 2),
                child: Text(all ? 'Show less' : 'Show all ${tasks.length} steps', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: C.primary)),
              ),
            ),
          const Spacer(),
          GestureDetector(
            key: const ValueKey('check_help'),
            behavior: HitTestBehavior.opaque,
            onTap: () => openHelp(context),
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: Text('Need help?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: C.muted)),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// A tall video card for the horizontal "stories" strip.
class _StoryCard extends StatelessWidget {
  final Video video;
  final VoidCallback onTap;
  const _StoryCard({required this.video, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: 0.96,
        child: Container(
          width: 148,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [video.hue.withValues(alpha: 0.95), Color.lerp(video.hue, Colors.black, 0.55)!]),
            boxShadow: [BoxShadow(color: video.hue.withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 10))],
          ),
          child: Stack(children: [
            if (!video.written)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(fit: StackFit.expand, children: [
                    VideoPoster(video),
                    DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withValues(alpha: 0.55)]))),
                  ]),
                ),
              ),
            if (video.duration.isNotEmpty)
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(8)),
                  child: Text(video.duration, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
              ),
            Center(
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.35))),
                child: Icon(video.written ? PIconsFill.quotes : PIconsFill.play, color: Colors.white, size: 24),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [for (var i = 0; i < 5; i++) Icon(i < video.rating ? PIconsFill.star : PIconsRegular.star, size: 12, color: const Color(0xFFFFC21A))]),
                const SizedBox(height: 6),
                Text(video.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
                Text(video.job, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white.withValues(alpha: 0.75))),
              ]),
            ),
          ]),
        ),
      );
}


/// The row of quick-send buttons. Hold one and drop it on another to change the order; the order is remembered.
class _QuickActions extends StatefulWidget {
  final List<(IconData, String, Color, VoidCallback)> items;
  const _QuickActions({required this.items});
  @override
  State<_QuickActions> createState() => _QuickActionsState();
}

class _QuickActionsState extends State<_QuickActions> {
  static const _key = 'home_quick_order';
  late List<String> order = [for (final i in widget.items) i.$2];
  String? dragging, over;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final saved = p.getStringList(_key);
      final names = {for (final i in widget.items) i.$2};
      if (saved != null && saved.length == names.length && saved.every(names.contains) && mounted) setState(() => order = saved);
    }).catchError((_) {});
  }

  void _move(String from, String to) {
    if (from == to) return;
    final next = List.of(order);
    final fi = next.indexOf(from);
    next.removeAt(fi);
    next.insert(next.indexOf(to) + (fi < next.indexOf(to) ? 1 : 0), from);
    HapticFeedback.mediumImpact();
    setState(() => order = next);
    SharedPreferences.getInstance().then((p) => p.setStringList(_key, next)).catchError((_) => false);
  }

  Widget _tile((IconData, String, Color, VoidCallback) it, {bool lifted = false, bool target = false}) => Column(children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: it.$3.withValues(alpha: C.dark ? 0.16 : 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: it.$3.withValues(alpha: target ? 0.9 : 0.2), width: target ? 2 : 1),
            boxShadow: lifted ? [BoxShadow(color: it.$3.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 8))] : null,
          ),
          child: Icon(it.$1, color: it.$3, size: 26),
        ),
        const SizedBox(height: 7),
        Text(it.$2, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
      ]);

  @override
  Widget build(BuildContext context) {
    final byName = {for (final i in widget.items) i.$2: i};
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      for (final name in order)
        _popIn(
          order.indexOf(name),
          DragTarget<String>(
          onWillAcceptWithDetails: (d) => d.data != name,
          onMove: (_) {
            if (over != name) setState(() => over = name);
          },
          onLeave: (_) {
            if (over == name) setState(() => over = null);
          },
          onAcceptWithDetails: (d) {
            setState(() => over = null);
            _move(d.data, name);
          },
          builder: (context, cand, _) => LongPressDraggable<String>(
            data: name,
            delay: const Duration(milliseconds: 240),
            hapticFeedbackOnStart: true,
            onDragStarted: () => setState(() => dragging = name),
            onDragEnd: (_) => setState(() {
              dragging = null;
              over = null;
            }),
            feedback: Material(
              color: Colors.transparent,
              child: Transform.scale(scale: 1.18, child: _tile(byName[name]!, lifted: true)),
            ),
            childWhenDragging: Opacity(opacity: 0.25, child: _tile(byName[name]!)),
            child: Pressable(
              onTap: byName[name]!.$4,
              scale: 0.92,
              child: AnimatedScale(
                scale: cand.isNotEmpty ? 1.12 : 1,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutBack,
                child: _tile(byName[name]!, target: cand.isNotEmpty),
              ),
            ),
          ),
        ),
        ),
    ]);
  }

  /// The buttons pop in one after another when Home opens.
  Widget _popIn(int i, Widget w) => reduceMotion(context)
      ? w
      : w.animate(key: ValueKey('qa-${widget.items[i % widget.items.length].$2}'), delay: (180 + 80 * i).ms).scale(begin: const Offset(0.5, 0.5), end: const Offset(1, 1), duration: 480.ms, curve: Curves.easeOutBack).fadeIn(duration: 260.ms);
}
