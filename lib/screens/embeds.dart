import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../media_data.dart';
import '../async_view.dart';
import '../entitlement.dart';
import '../motion.dart';
import '../theme.dart';
import '../web_data.dart';
import '../widgets.dart';

/// Embeds: put your testimonials on your own website with one line of code. Pro and up.
class EmbedsScreen extends StatelessWidget {
  const EmbedsScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncView<(List<EmbedItem>, Entitlement)>(
        load: () async => (await webRepo.embeds(), await loadEntitlement()),
        builder: (context, d, refresh) => RefreshIndicator(color: C.primary, onRefresh: refresh, child: _Body(initial: d.$1, ent: d.$2)),
      );
}

class _Body extends StatefulWidget {
  final List<EmbedItem> initial;
  final Entitlement ent;
  const _Body({required this.initial, required this.ent});
  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  late final list = List.of(widget.initial);
  /// The guide is shown once before the first embed is made, and any time from its own button.
  static bool _guideSeen = false;

  Future<void> _guide() async {
    _guideSeen = true;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EmbedGuideScreen()));
  }

  static const _hosts = ['Hostinger', 'GoDaddy', 'Wix', 'Squarespace', 'WordPress', 'Namecheap', 'Bluehost', 'Other'];

  void _create() {
    if (!widget.ent.allows('embeds')) {
      showUpgrade(context, widget.ent, 'embeds', 'Embeds');
      return;
    }
    if (!_guideSeen) {
      _guide().then((_) {
        if (mounted) _create();
      });
      return;
    }
    final name = TextEditingController();
    final site = TextEditingController();
    final user = TextEditingController();
    final pass = TextEditingController();
    final note = TextEditingController();
    var layout = 'wall';
    var count = 6.0;
    var host = 'Hostinger';
    var phase = 0; // 0 the form, 1 the lock closing, 2 sent
    showSheet(
      context,
      StatefulBuilder(
        builder: (ctx, set) {
          if (phase > 0) return _SendingPanel(sent: phase == 2);
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const H2('New embed'),
            const SizedBox(height: 14),
            Field('Name', controller: name, hint: 'Home page wall'),
            const Text('Layout', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Wrap(runSpacing: 8, children: [
              AppChip('Wall (grid)', active: layout == 'wall', onTap: () => set(() => layout = 'wall')),
              AppChip('Carousel', active: layout == 'carousel', onTap: () => set(() => layout = 'carousel')),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              const Expanded(child: Text('Testimonials to show', style: TextStyle(fontWeight: FontWeight.w800))),
              Text('${count.round()}', style: TextStyle(fontWeight: FontWeight.w800, color: C.primary)),
            ]),
            Slider(value: count, min: 3, max: 12, divisions: 9, activeColor: C.primary, onChanged: (v) => set(() => count = v)),
            const SizedBox(height: 6),
            const Text('Your website', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Muted('Tell us where it is hosted and how to log in. Our team puts the embed on your site for you.', size: 13),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final h in _hosts) AppChip(h, active: host == h, onTap: () => set(() => host = h))]),
            const SizedBox(height: 14),
            Field('Website address', controller: site, hint: 'www.yourbusiness.com', keyboard: TextInputType.url),
            Field('Login email or username', controller: user, hint: 'The one you use to sign in to $host', keyboard: TextInputType.emailAddress),
            Field('Password', controller: pass, hint: 'Your $host password', obscure: true),
            Field('Anything we should know (optional)', controller: note, hint: 'Which page it should go on', lines: 2),
            Row(children: [
              Icon(Icons.lock_rounded, size: 14, color: C.muted),
              const SizedBox(width: 6),
              const Expanded(child: Muted('Sent securely to our team and stored encrypted. It is never shown again in the app.', size: 12)),
            ]),
            const SizedBox(height: 12),
            AppButton('Submit', icon: Icons.lock_rounded, onTap: () async {
              if (name.text.trim().isEmpty) return showMsg(context, 'Give the embed a name.');
              if (site.text.trim().length < 3) return showMsg(context, 'Enter your website address.');
              if (user.text.trim().isEmpty || pass.text.isEmpty) return showMsg(context, 'Enter the login email and password for your website.');
              set(() => phase = 1);
              final minimum = Future<void>.delayed(const Duration(milliseconds: 1600)); // so the lock is seen closing
              try {
                final e = await webRepo.createEmbed(name: name.text.trim(), layout: layout, count: count.round());
                await webRepo.sendEmbedAccess(e.id, host: host, site: site.text.trim(), username: user.text.trim(), password: pass.text, note: note.text.trim());
                await minimum;
                pass.clear();
                set(() => phase = 2);
                mediaRevision.value++; // Home reloads, so the checklist step for the website ticks
                if (mounted) setState(() => list.insert(0, EmbedItem(id: e.id, name: e.name, layout: e.layout, count: e.count, created: e.created, setup: 'received')));
                await Future<void>.delayed(const Duration(milliseconds: 2400));
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (err) {
                pass.clear();
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) showMsg(context, err.toString().replaceFirst('Exception: ', ''));
              }
            }),
          ]);
        },
      ),
    );
  }

  Future<void> _delete(EmbedItem e) async {
    setState(() => list.remove(e));
    try {
      await webRepo.deleteEmbed(e.id);
    } catch (_) {
      if (mounted) setState(() => list.insert(0, e));
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(reveal: false, children: [
        const Muted('Show your testimonials on your own website. Tell us where it lives and our team sets it up for you. It updates when you publish new ones.').reveal(context, 0),
        if (!widget.ent.allows('embeds')) ...[
          const SizedBox(height: 12),
          const InfoBanner('Embeds are a Pro feature. Change your plan under Plan & billing to create them.', icon: Icons.lock_rounded).reveal(context, 1),
        ],
        const SizedBox(height: 14),
        AppButton('New embed', icon: Icons.add_rounded, small: true, onTap: _create).reveal(context, 2),
        const SizedBox(height: 8),
        AppButton('Read the guide first', icon: Icons.menu_book_rounded, small: true, style: BtnStyle.ghost, onTap: _guide),
        const SizedBox(height: 14),
        if (list.isEmpty) const EmptyState(Icons.code_rounded, 'No embeds yet', 'Create one and our team puts your testimonials on your website.'),
        for (var i = 0; i < list.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(list[i].name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                  IconButton(onPressed: () => _delete(list[i]), icon: Icon(Icons.delete_outline_rounded, color: C.muted, size: 20), visualDensity: VisualDensity.compact),
                ]),
                Muted('${list[i].layout == 'wall' ? 'Wall' : 'Carousel'} · ${list[i].count} testimonials · ${list[i].created}', size: 12.5),
                const SizedBox(height: 10),
                Row(children: [
                  Icon(list[i].setup == 'received' ? Icons.check_circle_rounded : Icons.hourglass_empty_rounded, size: 17, color: list[i].setup == 'received' ? C.green : C.muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text(list[i].setup == 'received' ? 'Sent to our team. They are working on it.' : 'Waiting for your website details.', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: list[i].setup == 'received' ? C.green : C.muted))),
                ]),
              ]),
            ),
          ).reveal(context, 3 + i, 0.08),
        const SizedBox(height: 80),
      ]);
}

/// A short guide to putting testimonials on your own website, shown before the first embed is made.
class EmbedGuideScreen extends StatefulWidget {
  const EmbedGuideScreen({super.key});
  @override
  State<EmbedGuideScreen> createState() => _EmbedGuideScreenState();
}

class _EmbedGuideScreenState extends State<EmbedGuideScreen> {
  final _pages = PageController();
  int page = 0;
  static const _steps = [
    (Icons.dashboard_customize_rounded, 'Pick how it looks', 'Choose a wall of testimonials or a carousel, and how many to show. You can make as many as you like.'),
    (Icons.language_rounded, 'Tell us where your website lives', 'Choose your host, such as Hostinger, then give us the login for your website. It is stored encrypted and never shown again.'),
    (Icons.lock_rounded, 'We do the rest', 'Tap Submit and the lock closes. Our team receives it and starts putting your testimonials on your site. You can see its progress on the embed.'),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Column(children: [
            const Padding(padding: EdgeInsets.fromLTRB(20, 12, 20, 0), child: Align(alignment: Alignment.centerLeft, child: H2('Your testimonials on your website'))),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => page = i),
                children: [
                  for (final s in _steps)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        GlossIcon(s.$1, C.primary, size: 84),
                        const SizedBox(height: 26),
                        Text(s.$2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        Muted(s.$3, size: 15, align: TextAlign.center),
                      ]),
                    ),
                ],
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _steps.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == page ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(color: i == page ? C.primary : C.border, borderRadius: BorderRadius.circular(4)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.all(20),
              child: AppButton(page == _steps.length - 1 ? 'Got it' : 'Next', onTap: () {
                if (page == _steps.length - 1) {
                  Navigator.of(context).pop();
                } else {
                  _pages.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
                }
              }),
            ),
          ]),
        ),
      );
}

/// The lock closing, then "Sent": shown in place of the form while the details go to our team.
class _SendingPanel extends StatefulWidget {
  final bool sent;
  const _SendingPanel({required this.sent});
  @override
  State<_SendingPanel> createState() => _SendingPanelState();
}

class _SendingPanelState extends State<_SendingPanel> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    return SizedBox(
      height: 250,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(
          width: 120,
          height: 120,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            switchInCurve: Curves.elasticOut,
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a.drive(CurveTween(curve: Curves.easeOut)), child: child)),
            child: widget.sent
                ? Icon(Icons.check_circle_rounded, key: const ValueKey('sent'), size: 96, color: C.green)
                : AnimatedBuilder(
                    key: const ValueKey('lock'),
                    animation: c,
                    builder: (context, _) {
                      final t = still ? 0.9 : c.value;
                      // Rings spread out while the lock is open, then it snaps shut with a small pop.
                      final closed = t > 0.55;
                      final pop = closed ? 1 + math.sin(((t - 0.55) / 0.45).clamp(0.0, 1.0) * math.pi) * 0.18 : 1.0;
                      return Stack(alignment: Alignment.center, children: [
                        for (var i = 0; i < 2; i++)
                          Opacity(
                            opacity: (1 - ((t + i * 0.5) % 1)) * 0.35,
                            child: Container(width: 56 + 60 * ((t + i * 0.5) % 1), height: 56 + 60 * ((t + i * 0.5) % 1), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.primary, width: 2))),
                          ),
                        Transform.scale(scale: pop, child: Icon(closed ? Icons.lock_rounded : Icons.lock_open_rounded, size: 64, color: C.primary)),
                      ]);
                    },
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Text(widget.sent ? 'Sent' : 'Locking it up...', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Muted(widget.sent ? 'Our team has received it and will start working on it.' : 'Sending your details securely.', size: 14, align: TextAlign.center),
      ]),
    );
  }
}
