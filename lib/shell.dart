import 'dart:async';
import 'dart:ui' as ui;
import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/services.dart';
import './icons.dart';
import 'fingerprint_tile.dart';
import 'liquid_bar.dart';
import 'motion.dart';
import 'order_store.dart';
import 'guide.dart';
import 'identity.dart';
import 'theme.dart';
import 'theme_controller.dart';
import 'widgets.dart';
import 'screens/media_explore.dart';
import 'screens/media_viewers.dart';
import 'screens/overview.dart';
import 'screens/search.dart';
import 'screens/testimonials.dart';
import 'screens/create_content.dart';
import 'screens/section_tabs.dart';
import 'screens/leads.dart';
import 'screens/your_pages.dart';
import 'screens/connected_accounts.dart';
import 'screens/billing.dart';
import 'screens/settings.dart';
import 'screens/admin.dart';
import 'screens/additional_services.dart';
import 'screens/notifications.dart';
import 'screens/assistant.dart';
import 'screens/invite_composer.dart';
import 'screens/record.dart';
import 'screens/help.dart';
import 'screens/inbox.dart';
import 'screens/media_widgets.dart';
import 'screens/gallery.dart';
import 'screens/templates.dart';
import 'screens/verification.dart';
import 'screens/review_requests.dart';
import 'screens/referrals.dart';
import 'screens/video_settings.dart';
import 'screens/support_chat.dart';
import 'screens/security.dart';
import 'screens/marketing_email.dart';
import 'screens/workspaces.dart';
import 'repo.dart';

class Section {
  final String title, blurb;
  final IconData icon, iconFill;
  final Color color;
  final Widget Function(ShellState) build;
  const Section(this.title, this.blurb, this.icon, this.iconFill, this.color, this.build);
}

/// Index of the virtual "More" page (the grid of every other section).
const kMoreIndex = 13;

/// Index of the Media tab (stories and reels).
const kMediaIndex = 14;

/// App shell: floating frosted tab bar, a quick-create button in the middle, a large page header,
/// and a "More" grid for everything that isn't a main tab.
class Shell extends StatefulWidget {
  final int initialIndex;
  const Shell({super.key, this.initialIndex = 0});
  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  late int index = widget.initialIndex;
  int unread = 0; // new conversations, shown on the message icon
  /// Which part of Media the Instagram-style bar shows: 0 feed, 1 explore, 3 your profile (2 is Reels, which opens full screen).
  int mediaTab = 0;
  int unreadNotifications = 0; // shown on the bell
  bool _exitArmed = false; // after one Back press on Home, a second one within 2 seconds leaves the app
  Timer? _exitTimer;

  void _nameChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    businessName.removeListener(_nameChanged);
    _exitTimer?.cancel();
    super.dispose();
  }

  /// The numbers on the message icon and the bell, read again (after a request changes status, for example).
  void refreshBadges() {
    repo.leads().then((l) {
      if (mounted) setState(() => unread = l.where((x) => x.status == 'new').length);
    }).catchError((_) {});
    _loadUnreadNotifications();
  }

  void _loadUnreadNotifications() {
    repo.notifications().then((l) {
      if (mounted) setState(() => unreadNotifications = l.where((n) => !n.read).length);
    }).catchError((_) {});
  }

  @override
  void initState() {
    super.initState();
    _loadUnreadNotifications();
    businessName.addListener(_nameChanged);
    loadIdentity();
    GuideStore.load();
    if (GuideStore.pendingTour) {
      // Someone just signed in or started the trial: show the welcome tour once.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        GuideStore.pendingTour = false;
        await GuideStore.load();
        if (mounted && !GuideStore.tourSeen) GuideStore.showTour(context);
      });
    }
    repo.leads().then((l) {
      if (mounted) setState(() => unread = l.where((x) => x.status == 'new').length);
    }).catchError((_) {});
  }

  /// Sections shown directly on the tab bar.
  static List<int> get tabs => launchMode ? const [0, 1, 15] : const [0, 1, kMediaIndex];

  late final List<Section> sections = [
    Section('Overview', 'Your proof at a glance', PIconsRegular.house, PIconsFill.house, C.primary, (s) => OverviewScreen(shell: s)),
    Section('Testimonials', 'Videos and reviews from customers', PIconsRegular.quotes, PIconsFill.quotes, const Color(0xFFFF8A80), (s) => const TestimonialsScreen()),
    Section('Create your posting', 'Turn reviews into posts', PIconsRegular.magicWand, PIconsFill.magicWand, const Color(0xFF1FC9A4), (s) => const CreateContentScreen()),
    Section('Business Phonebook', 'Customers to ask', PIconsRegular.addressBook, PIconsFill.addressBook, const Color(0xFF3E94F5), (s) => const PhonebookTabs()),
    Section('Leads and Requests', 'People asking for your work', PIconsRegular.handshake, PIconsFill.handshake, const Color(0xFFFFC21A), (s) => const LeadsScreen()),
    Section('Automations', 'Ask at the right moment', PIconsRegular.lightning, PIconsFill.lightning, const Color(0xFFF2A100), (s) => const AutomationsTabs()),
    Section('Your pages', 'Review page, listing, website', PIconsRegular.browsers, PIconsFill.browsers, const Color(0xFF1FC9A4), (s) => const YourPagesScreen()),
    Section('Publishing', 'Posts and schedule', PIconsRegular.rocketLaunch, PIconsFill.rocketLaunch, const Color(0xFF0B5FC4), (s) => const PublishingTabs()),
    Section('Connected accounts', 'Google, Facebook and more', PIconsRegular.shareNetwork, PIconsFill.shareNetwork, const Color(0xFF3E94F5), (s) => const ConnectedAccountsScreen()),
    Section('Plan & billing', 'Your plan and invoices', PIconsRegular.creditCard, PIconsFill.creditCard, const Color(0xFF0FA386), (s) => const BillingTabs()),
    Section('Settings', 'Profile, branding, privacy', PIconsRegular.gear, PIconsFill.gear, const Color(0xFF8A9BB8), (s) => const SettingsScreen()),
    Section('Admin control', 'Staff tools', PIconsRegular.shieldCheck, PIconsFill.shieldCheck, const Color(0xFFE4513F), (s) => const AdminScreen()),
    Section('Additional services', 'Rewards, ads, referrals', PIconsRegular.stack, PIconsFill.stack, const Color(0xFFFF6B5E), (s) => const AdditionalServicesScreen()),
    Section('More', 'Everything else', PIconsRegular.dotsNine, PIconsFill.dotsNine, C.primary, (s) => _MoreGrid(shell: s)),
    Section('Media', 'Stories and reels', PIconsRegular.playCircle, PIconsFill.playCircle, const Color(0xFFFF6B5E), (s) => MediaHome(shell: s)),
    Section('Gallery', 'Your videos, pictures and documents', Icons.photo_library_outlined, Icons.photo_library_rounded, const Color(0xFF3E94F5), (s) => const GalleryScreen()),
    Section('Contact bundles', 'Email a group of customers', Icons.groups_outlined, Icons.groups_rounded, const Color(0xFF0B5FC4), (s) => const PhonebookTabs(initial: 2)),
    Section('Calendar', 'What is going out and when', Icons.calendar_month_outlined, Icons.calendar_month_rounded, const Color(0xFF0FA386), (s) => const PhonebookTabs(initial: 3)),
    Section('Review templates', 'Questions customers answer', Icons.quiz_outlined, Icons.quiz_rounded, const Color(0xFFF2A100), (s) => const TemplatesScreen()),
    Section('Verification', 'Get your blue tick', Icons.verified_outlined, Icons.verified_rounded, const Color(0xFF3E94F5), (s) => const VerificationScreen()),
    Section('Review requests', 'People asking to review you', Icons.how_to_reg_outlined, Icons.how_to_reg_rounded, const Color(0xFFFF8A80), (s) => const ReviewRequestsScreen()),
    Section('Referrals', 'Earn credit for new businesses', Icons.card_giftcard_outlined, Icons.card_giftcard_rounded, const Color(0xFFFF6B5E), (s) => const ReferralHubScreen()),
    Section('Video settings', 'Subtitles and watermark', Icons.closed_caption_outlined, Icons.closed_caption_rounded, const Color(0xFF8A9BB8), (s) => const VideoSettingsScreen()),
    Section('Embeds', 'Show reviews on your website', Icons.code_outlined, Icons.code_rounded, const Color(0xFF1FC9A4), (s) => const PublishingTabs(initial: 2)),
    Section('Support', 'Chat with the ViewRec team', Icons.support_agent_outlined, Icons.support_agent_rounded, const Color(0xFF1FC9A4), (s) => const SupportChatScreen(avoidTabBar: true)),
    Section('Security', 'Two-step sign-in and devices', Icons.shield_outlined, Icons.shield_rounded, const Color(0xFFE4513F), (s) => const SecurityScreen()),
    Section('Marketing email', 'Write to your customers', Icons.campaign_outlined, Icons.campaign_rounded, const Color(0xFFFFC21A), (s) => const MarketingEmailScreen()),
    Section('Workspaces', 'Switch between businesses', Icons.swap_horizontal_circle_outlined, Icons.swap_horizontal_circle_rounded, const Color(0xFF3E94F5), (s) => const WorkspacesScreen()),
  ];

  /// The sections that run on sample data when the app is connected to the live website (it does not have them yet).
  static const _sampleOnly = {kMediaIndex, 16, 17, 18, 19, 20, 21, 22, 23, 25, 26};

  /// Sections that are not shown at all in the store build (see [launchMode]): everything that is sample data, plus Admin control and Additional
  /// services, which hold only sample pages today.
  static const hiddenInLaunch = {kMediaIndex, 11, 12, 16, 17, 18, 19, 20, 21, 22, 23, 25, 26};
  static bool isHidden(int i) => launchMode && hiddenInLaunch.contains(i);

  Widget _withSampleNote(Widget child, int i) {
    if (!showSampleNotices || !_sampleOnly.contains(i) || (usingCompanion && companionSections.contains(i))) return child;
    return Column(children: [
      const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 4), child: InfoBanner('Sample data. This part is not connected to the live website yet.', icon: Icons.science_outlined)),
      Expanded(child: child),
    ]);
  }

  void goTo(int i) {
    if (i == index || isHidden(i)) return;
    mediaTab = 0;
    HapticFeedback.selectionClick();
    setState(() {
      index = i;
      scrolled = false;
    });
  }

  bool scrolled = false;

  Future<void> push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  /// Which of the five bar slots the water droplet sits behind.
  int get _slot => switch (index) { 0 => 0, 1 => 1, kMediaIndex => 3, 15 when launchMode => 3, _ => 4 };

  String get _greeting {
    final h = DateTime.now().hour;
    return h < 5 ? 'Good night' : h < 12 ? 'Good morning' : h < 18 ? 'Good afternoon' : 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final sec = sections[index];
    final typing = MediaQuery.of(context).viewInsets.bottom > 0; // the keyboard is up: the tab bar steps aside
    return PopScope(
      // The phone's Back button walks back through the app instead of closing it:
      // a section opened from More goes back to More, a tab goes back to Home, and Home asks twice before leaving.
      canPop: index == 0 && _exitArmed,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (index == kMediaIndex && mediaTab != 0) {
          setState(() => mediaTab = 0);
          return;
        }
        if (index != 0) {
          goTo(tabs.contains(index) || index == kMoreIndex ? 0 : kMoreIndex);
          return;
        }
        setState(() => _exitArmed = true);
        showMsg(context, 'Press Back again to leave the app');
        _exitTimer?.cancel();
        _exitTimer = Timer(const Duration(seconds: 2), () {
          if (mounted) setState(() => _exitArmed = false);
        });
      },
      child: Scaffold(
      body: Stack(children: [
        Column(children: [
          // The header takes the status-bar space once; pages below must not add it again.
          AnimatedContainer(
            duration: kMed,
            curve: kCurve,
            decoration: BoxDecoration(
              color: scrolled ? C.bg.withValues(alpha: 0.94) : Colors.transparent,
              border: Border(bottom: BorderSide(color: scrolled ? C.border : Colors.transparent)),
              boxShadow: scrolled && !C.dark ? const [BoxShadow(color: Color(0x0F1B1550), blurRadius: 16, offset: Offset(0, 6))] : null,
            ),
            child: SafeArea(bottom: false, child: _header(sec)),
          ),
          GuideTip(section: index),
          Expanded(
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) {
                if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
                  final s = n.metrics.pixels > 8;
                  if (s != scrolled) setState(() => scrolled = s);
                }
                return false;
              },
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: PageTransitionSwitcher(
                  duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 420),
                  transitionBuilder: (child, anim, secAnim) => FadeThroughTransition(animation: anim, secondaryAnimation: secAnim, fillColor: Colors.transparent, child: child),
                  child: KeyedSubtree(key: ValueKey(index), child: _withSampleNote(sec.build(this), index)),
                ),
              ),
            ),
          ),
        ]),
        if (!typing) ..._bars(context),
      ]),
    ));
  }

  // ---------- header ----------
  Widget _round(Widget icon, VoidCallback onTap, {int? badge}) => Pressable(
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: C.surface, shape: BoxShape.circle, border: Border.all(color: C.border), boxShadow: C.shadow),
            child: Center(child: icon),
          ),
          if (badge != null)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: C.rec, borderRadius: BorderRadius.circular(999), border: Border.all(color: C.bg, width: 2)),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: FadeTransition(opacity: a, child: c)),
                  child: Text('$badge', key: ValueKey(badge), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ),
        ]),
      );

  Widget _header(Section sec) {
    final isTab = tabs.contains(index) || index == kMoreIndex;
    final overview = index == 0;
    final media = index == kMediaIndex;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        if (!isTab) ...[
          _round(Icon(PIconsBold.caretLeft, size: 18, color: C.text), () => goTo(kMoreIndex)),
          const SizedBox(width: 12),
        ],
        if (media) ...[
          _round(Icon(PIconsBold.caretLeft, size: 18, color: C.text), () => goTo(0)),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (overview) Text(_greeting, style: TextStyle(fontSize: 13, color: C.muted, fontWeight: FontWeight.w600)),
            AnimatedSwitcher(
              duration: kMed,
              transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(a), child: c)),
              child: FittedBox(
                key: ValueKey(sec.title),
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  overview ? myBusiness : sec.title,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.8, height: 1.15),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        if (!media) ...[
          _round(Icon(Icons.search_rounded, size: 21, color: C.text), () => push(SearchScreen(shell: this))),
          const SizedBox(width: 10),
        ],
        _round(
          reduceMotion(context)
              ? Icon(PIconsRegular.bell, size: 19, color: C.text)
              : Icon(PIconsRegular.bell, size: 19, color: C.text).animate(key: const ValueKey('bell'), delay: 1400.ms).shake(hz: 4, rotation: 0.28, duration: 700.ms, curve: Curves.easeOut),
          () => push(NotificationsScreen(shell: this)).then((_) => _loadUnreadNotifications()),
          badge: unreadNotifications > 0 ? unreadNotifications : null,
        ),
        const SizedBox(width: 10),
        _round(Transform.rotate(angle: -0.5, child: Icon(Icons.send_outlined, size: 20, color: C.text)), () => push(const InboxScreen()).then((_) => repo.leads().then((l) {
              if (mounted) setState(() => unread = l.where((x) => x.status == 'new').length);
            }).catchError((_) {})), badge: unread > 0 ? unread : null),
      ]),
    );
  }

  // ---------- floating bar ----------
  Widget _tab(int section, String label) {
    final sel = index == section || (section == kMoreIndex && !tabs.contains(index));
    final s = sections[section];
    return Expanded(
      child: Pressable(
        onTap: () => goTo(section),
        scale: 0.94,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          // The chosen icon floats up into the liquid bubble.
          AnimatedSlide(
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeInOutCubic,
            offset: Offset(0, sel ? -0.7 : 0),
            child: SizedBox(
              width: 46,
              height: 30,
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: Icon(sel ? s.iconFill : s.icon, key: ValueKey(sel), size: sel ? 25 : 22, color: sel ? Colors.white : C.muted),
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 500),
            style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 11, fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: sel ? C.primary : C.muted),
            child: Text(label),
          ),
        ]),
      ),
    );
  }

  /// The bar on the Media page, laid out like Instagram's: feed, explore, create, reels and your profile.
  Widget _instaBar(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    Widget item(String label, Widget Function(bool on) icon, int tab, {VoidCallback? onTap}) {
      final on = mediaTab == tab && tab != 2;
      return Expanded(
        child: Pressable(
          scale: 0.86,
          onTap: onTap ?? () => setState(() => mediaTab = tab),
          child: Semantics(
            label: label,
            button: true,
            selected: on,
            child: SizedBox(
              height: 58,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                AnimatedScale(
                  scale: on ? 1.14 : 1,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutBack,
                  child: AnimatedSwitcher(duration: kFast, switchInCurve: Curves.easeOutBack, transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c), child: KeyedSubtree(key: ValueKey(on), child: icon(on))),
                ),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: kMed,
                  curve: kCurve,
                  width: on ? 5 : 0,
                  height: on ? 5 : 0,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFF9CE34), Color(0xFFEE2A7B), Color(0xFF6228D7)])),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: _swap(
        visible: index == kMediaIndex,
        // The icons rise in one after another, so the bar feels built rather than switched.
        child: ClipRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            padding: EdgeInsets.only(bottom: bottom),
            decoration: BoxDecoration(color: C.surface.withValues(alpha: C.dark ? 0.82 : 0.9), border: Border(top: BorderSide(color: C.border))),
            child: Row(children: [
              item('Feed', (on) => Icon(on ? Icons.home_rounded : Icons.home_outlined, size: 29, color: C.text), 0),
              item('Explore', (on) => Icon(on ? Icons.explore_rounded : Icons.explore_outlined, size: 29, color: C.text), 1),
              item(
                'Create',
                (on) => Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: const LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [Color(0xFFF9CE34), Color(0xFFEE2A7B), Color(0xFF6228D7)]),
                    boxShadow: [BoxShadow(color: const Color(0xFFEE2A7B).withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  child: const Icon(Icons.add_rounded, size: 22, color: Colors.white),
                ),
                4,
                onTap: () => showCreateSheet(context),
              ),
              item('Reels', (on) => Icon(Icons.movie_filter_outlined, size: 29, color: C.text), 2, onTap: _openReels),
              item(
                'Your profile',
                (on) => Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: on ? null : const SweepGradient(colors: [Color(0xFFF9CE34), Color(0xFFEE2A7B), Color(0xFF6228D7), Color(0xFFF9CE34)]),
                    border: on ? Border.all(color: C.text, width: 2) : null,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(1.5),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: C.surface),
                    child: Avatar(myBusiness, size: 24),
                  ),
                ),
                3,
              ),
            ]),
          ),
        ),
      ),
      ),
    );
  }

  /// Slides a bar up from below and fades it in, or slides it down and fades it out. A bar that is out of view cannot be tapped.
  Widget _swap({required bool visible, required Widget child}) {
    final still = reduceMotion(context);
    final d = still ? Duration.zero : const Duration(milliseconds: 460);
    return ExcludeSemantics(
      excluding: !visible,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, 1.3),
        duration: d,
        curve: visible ? Curves.easeOutCubic : Curves.easeInCubic,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: d,
          curve: visible ? const Interval(0.15, 1, curve: Curves.easeOut) : Curves.easeIn,
          child: AnimatedScale(scale: visible ? 1 : 0.94, duration: d, curve: Curves.easeOutCubic, child: child),
        ),
      ),
      ),
    );
  }

  /// Reels full screen, from the bar.
  Future<void> _openReels() async {
    try {
      final list = await repo.reels();
      if (!mounted || list.isEmpty) return;
      Navigator.of(context).push(PageRouteBuilder(opaque: false, pageBuilder: (_, __, ___) => ReelsViewer(reels: list, onChanged: () {})));
    } catch (_) {
      if (mounted) showMsg(context, "Couldn't open Reels. Try again.");
    }
  }

  /// Both bars stay in the tree and trade places: the normal one slides down as the Instagram-style one rises, and back.
  List<Widget> _bars(BuildContext context) => [_bar(context), _instaBar(context)];

  Widget _bar(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Positioned(
      left: 14,
      right: 14,
      bottom: bottom + 4,
      child: _swap(
        visible: index != kMediaIndex,
        child: LiquidNavBar(selected: _slot, children: [
          _tab(0, 'Home'),
          _tab(1, 'Reviews'),
          Expanded(child: Center(child: _centerButton())),
          if (launchMode) _tab(15, 'Gallery') else _tab(kMediaIndex, 'Media'),
          _tab(kMoreIndex, 'More'),
        ]),
      ),
    );
  }

  Widget _centerButton() => Pressable(
        onTap: _quickCreate,
        scale: 0.9,
        child: Transform.translate(
          offset: const Offset(0, -4),
          child: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3E94F5), Color(0xFF0B5FC4)]),
              boxShadow: C.glow,
            ),
            child: const Icon(PIconsBold.plus, color: Colors.white, size: 24),
          ),
        ),
      );

  void _quickCreate() {
    final nav = Navigator.of(context);
    void closeThen(VoidCallback f) {
      nav.pop();
      f();
    }

    final actions = <(IconData, String, Color, VoidCallback)>[
      (PIconsRegular.paperPlaneTilt, 'Send invitation', C.primary, () => closeThen(() => push(const InviteComposerScreen()))),
      (PIconsRegular.link, 'Get video link', const Color(0xFF3E94F5), () => closeThen(() => showVideoLinkSheet(context))),
      (PIconsRegular.videoCamera, 'Preview recording', C.rec, () => closeThen(() => push(const RecordScreen()))),
      (PIconsRegular.magicWand, 'Create a post', const Color(0xFF1FC9A4), () => closeThen(() => goTo(2))),
      (PIconsRegular.userPlus, 'Add a contact', const Color(0xFF1FC9A4), () => closeThen(() => goTo(3))),
      (Icons.chat_bubble_outline_rounded, 'Ask assistant', const Color(0xFFF2A100), () => closeThen(() => push(const AssistantScreen()))),
    ];
    showSheet(
      context,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H2('Quick create'),
        const SizedBox(height: 4),
        const Muted('Start something in one tap.', size: 13),
        const SizedBox(height: 18),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 14,
          crossAxisSpacing: 12,
          childAspectRatio: 0.92,
          children: [
            for (var i = 0; i < actions.length; i++)
              Pressable(
                onTap: actions[i].$4,
                child: Column(mainAxisAlignment: MainAxisAlignment.start, children: [
                  GlossIcon(actions[i].$1, actions[i].$3, size: 62),
                  const SizedBox(height: 8),
                  Text(actions[i].$2, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.2)),
                ]).reveal(context, i, 0.12),
              ),
          ],
        ),
        const SizedBox(height: 6),
      ]),
    );
  }
}

/// The "More" page: every section that isn't a main tab, as a grid of tiles.
class _MoreGrid extends StatefulWidget {
  final ShellState shell;
  const _MoreGrid({required this.shell});
  @override
  State<_MoreGrid> createState() => _MoreGridState();
}

class _MoreGridState extends State<_MoreGrid> {
  ShellState get shell => widget.shell;

  // The first group follows the website's menu, in the same order. The second holds what only the app has.
  // Groups, Calendar, Email a group and Embeds live inside Business Phonebook and Publishing, as on the website.
  static const _defaults = <(String, String, List<int>)>[
    ('menu', 'Menu', [2, 15, 3, 4, 5, 6, 7, 8, 9, 10, 12, 11]),
    ('extras', 'Only in the app', [18, 20, 22, 24]),
  ];
  late final Map<String, List<int>> orders = {for (final g in _defaults) g.$1: List.of(g.$3)};

  @override
  void initState() {
    super.initState();
    for (final g in _defaults) {
      OrderStore.load('more_${g.$1}').then((saved) {
        if (saved != null && mounted) setState(() => orders[g.$1] = [for (final s in applyOrder([for (final i in g.$3) '$i'], saved, (s) => s)) int.parse(s)]);
      });
    }
  }

  void _move(String group, String from, String to) {
    final ids = movedBefore([for (final i in orders[group]!) '$i'], from, to);
    setState(() => orders[group] = [for (final s in ids) int.parse(s)]);
    OrderStore.save('more_$group', ids);
  }

  void _reset(String group) {
    setState(() => orders[group] = List.of(_defaults.firstWhere((g) => g.$1 == group).$3));
    OrderStore.clear('more_$group');
  }

  @override
  Widget build(BuildContext context) {
    var n = 0;
    return AppPage(reveal: false, children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: C.primarySoft),
              child: Icon(Icons.contrast_rounded, size: 20, color: C.primary),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Appearance', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                SizedBox(height: 2),
                Muted('Light, dark, or Special: airy by day, glassy at night', size: 12.5),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          Pills(const ['Light', 'Dark', 'Special'], ThemeController.instance.mode.index, (i) => ThemeController.instance.setMode(AppThemeMode.values[i])),
        ]),
      ).reveal(context, n++, 0.05),
      const SizedBox(height: 12),
      AppCard(
        key: const ValueKey('more_help'),
        onTap: () => openHelp(context),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: C.primarySoft),
            child: Icon(Icons.help_outline_rounded, size: 22, color: C.primary),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Help and guide', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              SizedBox(height: 2),
              Muted('Take the tour, tips and how each step works', size: 12.5),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ).reveal(context, n++, 0.05),
      const SizedBox(height: 8),
      for (final g in _defaults) ...[
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 12),
          child: Row(children: [
            Expanded(child: Text(g.$2.toUpperCase(), style: TextStyle(fontSize: 12, letterSpacing: 1.4, fontWeight: FontWeight.w800, color: C.muted))),
            if (orders[g.$1]!.join(',') != g.$3.join(','))
              GestureDetector(
                onTap: () => _reset(g.$1),
                child: Text('Reset order', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: C.primary)),
              )
            else
              Text('Press and hold to move', style: TextStyle(fontSize: 12, color: C.muted)),
          ]),
        ).reveal(context, n++, 0.05),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: MediaQuery.textScalerOf(context).scale(1) > 1.15 ? 0.9 : 1.02,
          children: [
            for (final i in orders[g.$1]!.where((i) => !ShellState.isHidden(i) && !(launchMode && i == 15)))
              ReorderItem(
                key: ValueKey('more_$i'),
                group: g.$1,
                id: '$i',
                radius: rLg,
                onMove: (from, to) => _move(g.$1, from, to),
                child: _tile(context, shell.sections[i], () => i == 24 ? shell.push(const SupportScreen()) : shell.goTo(i)),
              ),
          ],
        ),
        const SizedBox(height: 14),
      ],
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(children: [
          Tile(icon: PIconsRegular.question, title: 'Help & FAQs', onTap: () => shell.push(const HelpScreen())),
          Tile(icon: Icons.chat_bubble_outline_rounded, title: 'Ask the assistant', onTap: () => shell.push(const AssistantScreen())),
          const FingerprintTile(),
          Tile(
            icon: PIconsRegular.signOut,
            iconColor: C.rec,
            title: 'Sign out',
            divider: false,
            onTap: () => Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst),
          ),
        ]),
      ).reveal(context, n++, 0.06),
    ]);
  }

  Widget _tile(BuildContext context, Section s, VoidCallback onTap) => Pressable(
        onTap: onTap,
        scale: 0.96,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(rLg), border: Border.all(color: C.border), boxShadow: C.shadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [s.color.withValues(alpha: 0.95), s.color.withValues(alpha: 0.65)]),
                boxShadow: [BoxShadow(color: s.color.withValues(alpha: 0.32), blurRadius: 14, offset: const Offset(0, 6))],
              ),
              child: Icon(s.iconFill, color: Colors.white, size: 22),
            ),
            const Spacer(),
            Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, height: 1.2)),
            const SizedBox(height: 3),
            Text(s.blurb, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w500)),
          ]),
        ),
      );
}

/// The message sent with the video link.
String videoLinkMessage(String link) => 'Hi, would you record a short video about your experience? It takes two minutes and needs no account: $link';

/// The address that opens the phone's messages, email or WhatsApp with [text] already written in.
/// Spaces must go out as %20. A Uri built from queryParameters writes them as "+", and email apps show the plus signs.
Uri shareUri(String channel, String text) {
  final body = Uri.encodeComponent(text);
  return switch (channel) {
    'sms' => Uri.parse('sms:?body=$body'),
    'email' => Uri.parse('mailto:?subject=${Uri.encodeComponent('A quick favour')}&body=$body'),
    _ => Uri.parse('https://wa.me/?text=$body'),
  };
}

/// Opens the phone's messages, email or WhatsApp with a customer's personal review link already written in, or copies it when that app is not there.
Future<void> shareReviewLink(BuildContext context, String channel, {required String name, required String link}) async {
  final first = name.trim().split(' ').first;
  final text = 'Hi $first, would you leave us a quick review? It only takes a minute: $link';
  var ok = false;
  try {
    ok = await launchUrl(shareUri(channel, text), mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) showMsg(context, 'No app opened, so the message is copied. Paste it where you want.');
  }
}

/// "Get video link" sheet: copy / SMS / email / WhatsApp / preview / custom invitation.
/// Opens the phone's own messages, email or WhatsApp with the video link already written in, or copies the link when that app is not there.
Future<void> shareVideoLink(BuildContext context, String channel, {String link = 'https://viewrec.com/r/demo'}) async {
  final text = videoLinkMessage(link);
  final uri = shareUri(channel, text);
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) showMsg(context, 'No app opened, so the message is copied. Paste it where you want.');
  }
}

void showVideoLinkSheet(BuildContext context, {String link = 'https://viewrec.com/r/demo'}) {
  showSheet(
    context,
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const H2('Your video link'),
      const SizedBox(height: 4),
      const Muted('Share this one link. Customers record from their own phone, with no account and no download.', size: 13),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(rMd)),
        child: Row(children: [
          Icon(PIconsRegular.link, size: 18, color: C.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(link, style: const TextStyle(fontFamily: 'monospace', fontSize: 13))),
        ]),
      ),
      const SizedBox(height: 14),
      AppButton('Copy video link', icon: PIconsRegular.copy, onTap: () {
        Clipboard.setData(ClipboardData(text: link));
        Navigator.pop(context);
        showMsg(context, 'Link copied');
      }),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: AppButton('SMS', icon: PIconsRegular.chatText, style: BtnStyle.ghost, small: true, onTap: () {
          Navigator.pop(context);
          shareVideoLink(context, 'sms', link: link);
        })),
        const SizedBox(width: 8),
        Expanded(child: AppButton('Email', icon: PIconsRegular.envelopeSimple, style: BtnStyle.ghost, small: true, onTap: () {
          Navigator.pop(context);
          shareVideoLink(context, 'email', link: link);
        })),
        const SizedBox(width: 8),
        Expanded(child: AppButton('WhatsApp', icon: PIconsRegular.whatsappLogo, style: BtnStyle.ghost, small: true, onTap: () {
          Navigator.pop(context);
          shareVideoLink(context, 'whatsapp', link: link);
        })),
      ]),
      const SizedBox(height: 8),
      AppButton('Send custom invitation', icon: PIconsRegular.paperPlaneTilt, onTap: () {
        Navigator.pop(context);
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InviteComposerScreen()));
      }),
    ]),
  );
}

