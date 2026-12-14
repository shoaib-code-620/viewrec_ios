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

  static const _designs = [
    ('classic', 'Classic'),
    ('spotlight', 'Spotlight'),
    ('wall', 'Wall'),
    ('reels', 'Reels'),
    ('quote', 'Quote'),
    ('bubbles', 'Bubbles'),
    ('strip', 'Strip'),
  ];
  static const _colours = ['#2F6FE0', '#0FA386', '#E5484D', '#F5A623', '#8A5CF6', '#111827'];

  static String designName(String id) => _designs.firstWhere((d) => d.$1 == id, orElse: () => (id, id.isEmpty ? 'Wall' : '${id[0].toUpperCase()}${id.substring(1)}')).$2;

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
    var layout = 'wall';
    var theme = 'auto';
    var colour = _colours.first;
    var count = 6.0;
    var busy = false;
    showSheet(
      context,
      StatefulBuilder(
        builder: (ctx, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('New embed'),
          const SizedBox(height: 14),
          Field('Name', controller: name, hint: 'Home page wall'),
          const Text('Design', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final d in _designs) AppChip(d.$2, active: layout == d.$1, onTap: () => set(() => layout = d.$1))]),
          const SizedBox(height: 14),
          const Text('Theme', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in const [('auto', 'Match my site'), ('light', 'Light'), ('dark', 'Dark')]) AppChip(t.$2, active: theme == t.$1, onTap: () => set(() => theme = t.$1)),
          ]),
          const SizedBox(height: 14),
          const Text('Accent colour', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 8, children: [
            for (final c in _colours)
              Pressable(
                onTap: () => set(() => colour = c),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Color(int.parse('FF${c.substring(1)}', radix: 16)),
                    shape: BoxShape.circle,
                    border: Border.all(color: colour == c ? C.text : Colors.transparent, width: 2.5),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            const Expanded(child: Text('Testimonials to show', style: TextStyle(fontWeight: FontWeight.w800))),
            Text('${count.round()}', style: TextStyle(fontWeight: FontWeight.w800, color: C.primary)),
          ]),
          Slider(value: count, min: 3, max: 12, divisions: 9, activeColor: C.primary, onChanged: (v) => set(() => count = v)),
          const SizedBox(height: 6),
          const Muted('We never ask for your website login. To have us put it on your site, ask for a call from your ViewRec account on the website.', size: 12.5),
          const SizedBox(height: 12),
          AppButton(busy ? 'Creating...' : 'Create embed', icon: Icons.add_rounded, loading: busy, onTap: busy
              ? null
              : () async {
                  if (name.text.trim().isEmpty) return showMsg(context, 'Give the embed a name.');
                  set(() => busy = true);
                  try {
                    final e = await webRepo.createEmbed(name: name.text.trim(), layout: layout, count: count.round(), theme: theme, colour: colour);
                    mediaRevision.value++;
                    if (mounted) setState(() => list.insert(0, e));
                    if (ctx.mounted) Navigator.pop(ctx);
                  } catch (err) {
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) showMsg(context, err.toString().replaceFirst('Exception: ', ''));
                  }
                }),
        ]),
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
        const Muted('Show your testimonials on your own website. Pick a design and copy the code. It updates when you publish new ones.').reveal(context, 0),
        if (!widget.ent.allows('embeds')) ...[
          const SizedBox(height: 12),
          const InfoBanner('Embeds are a Pro feature. Change your plan under Plan & billing to create them.', icon: Icons.lock_rounded).reveal(context, 1),
        ],
        const SizedBox(height: 14),
        AppButton('New embed', icon: Icons.add_rounded, small: true, onTap: _create).reveal(context, 2),
        const SizedBox(height: 8),
        AppButton('Read the guide first', icon: Icons.menu_book_rounded, small: true, style: BtnStyle.ghost, onTap: _guide),
        const SizedBox(height: 14),
        if (list.isEmpty) const EmptyState(Icons.code_rounded, 'No embeds yet', 'Create one to put your testimonials on your website.'),
        for (var i = 0; i < list.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(list[i].name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                  IconButton(onPressed: () => _delete(list[i]), icon: Icon(Icons.delete_outline_rounded, color: C.muted, size: 20), visualDensity: VisualDensity.compact),
                ]),
                Muted('${designName(list[i].layout)} · ${list[i].count} testimonials · ${list[i].created}', size: 12.5),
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
    (Icons.dashboard_customize_rounded, 'Pick how it looks', 'Choose one of seven designs, a theme and a colour, and how many testimonials to show. You can make as many as you like.'),
    (Icons.language_rounded, 'We never ask for your login', 'You keep your website password to yourself. If you want help putting it on your site, ask for a call from your ViewRec account on the website.'),
    (Icons.lock_rounded, 'We do the rest', 'Tap Create embed and it appears in your list, ready to put on your website.'),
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
