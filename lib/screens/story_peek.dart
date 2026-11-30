import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import '../media_data.dart';
import '../widgets.dart';
import 'media_create.dart' show MediaView;

/// Press and hold a story circle and its story pops up over the page, like on other social apps. Let go and it closes.
/// Nothing is marked as seen: it is only a look.
class StoryPeek {
  static OverlayEntry? _entry;

  static bool get showing => _entry != null;

  static void show(BuildContext context, StoryGroup group) {
    hide();
    if (group.items.isEmpty) return;
    HapticFeedback.mediumImpact();
    final entry = OverlayEntry(builder: (_) => _PeekOverlay(group: group));
    _entry = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  static void hide() {
    _entry?.remove();
    _entry = null;
  }
}

class _PeekOverlay extends StatefulWidget {
  final StoryGroup group;
  const _PeekOverlay({required this.group});
  @override
  State<_PeekOverlay> createState() => _PeekOverlayState();
}

class _PeekOverlayState extends State<_PeekOverlay> with TickerProviderStateMixin {
  late final AnimationController pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))..forward();
  /// One slide lasts three seconds; the next one follows while you keep holding.
  late final AnimationController clock = AnimationController(vsync: this, duration: const Duration(seconds: 3))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() => index = (index + 1) % widget.group.items.length);
        clock.forward(from: 0);
      }
    })
    ..forward();
  int index = 0;

  @override
  void dispose() {
    pop.dispose();
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final item = g.items[index];
    final size = MediaQuery.sizeOf(context);
    final w = (size.width - 72).clamp(220.0, 320.0);
    final h = (w * 1.7).clamp(300.0, size.height - 220);
    return IgnorePointer(
      key: const ValueKey('story_peek'),
      child: AnimatedBuilder(
        animation: pop,
        builder: (context, child) {
          final t = Curves.easeOutCubic.transform(pop.value);
          return Stack(fit: StackFit.expand, children: [
            BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 14 * t, sigmaY: 14 * t),
              child: ColoredBox(color: Colors.black.withValues(alpha: 0.55 * t)),
            ),
            Center(child: Opacity(opacity: t, child: Transform.scale(scale: 0.8 + 0.2 * Curves.easeOutBack.transform(pop.value.clamp(0.0, 1.0)), child: child))),
          ]);
        },
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 40, offset: const Offset(0, 18))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Stack(fit: StackFit.expand, children: [
                DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [item.hue, Color.lerp(item.hue, Colors.black, 0.6)!]))),
                if (item.mediaPath != null) MediaView(path: item.mediaPath, isVideo: item.isVideo, hue: item.hue, play: true, sound: false, edits: item.edits),
                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x99000000), Color(0x00000000), Color(0x99000000)], stops: [0, 0.4, 1]))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      for (var i = 0; i < g.items.length; i++)
                        Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(2)),
                            child: AnimatedBuilder(
                              animation: clock,
                              builder: (context, _) => FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: i < index ? 1 : (i == index ? clock.value : 0),
                                child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2))),
                              ),
                            ),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Avatar(g.business, size: 34),
                      const SizedBox(width: 10),
                      Expanded(child: Text(g.mine ? 'Your story' : g.business, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15))),
                      Text(item.when, style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ]),
                    const Spacer(),
                    if (item.text.isNotEmpty)
                      Text(item.text, key: const ValueKey('peek_text'), style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800, height: 1.25)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
