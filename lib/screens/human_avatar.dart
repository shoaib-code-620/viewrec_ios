import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../motion.dart';

/// A friendly, human-looking assistant: it breathes, blinks, glances about and moves its lips while it talks.
/// Drawn in code, so it is sharp at any size, follows no licence and needs no download.
class HumanAvatar extends StatefulWidget {
  final double size;

  /// The lips move while this is true.
  final bool talking;

  /// The eyes look up and the brows lift, as if thinking.
  final bool thinking;

  /// She is listening to the person: steady eyes on them, brows slightly up, a small nod now and then.
  final bool listening;

  /// False gives a still picture, for small uses such as beside a chat bubble.
  final bool animate;
  const HumanAvatar({super.key, this.size = 120, this.talking = false, this.thinking = false, this.listening = false, this.animate = true});

  @override
  State<HumanAvatar> createState() => _HumanAvatarState();
}

class _HumanAvatarState extends State<HumanAvatar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 60));
  bool _running = false;

  void _sync(bool still) {
    final want = widget.animate && !still;
    if (want && !_running) {
      _c.repeat();
      _running = true;
    } else if (!want && _running) {
      _c.stop();
      _running = false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(reduceMotion(context));
  }

  @override
  void didUpdateWidget(HumanAvatar old) {
    super.didUpdateWidget(old);
    _sync(reduceMotion(context));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Semantics(
      label: 'ViewRec assistant',
      image: true,
      child: SizedBox(
        width: s,
        height: s,
        child: RepaintBoundary(
          child: ClipOval(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDCE9FF), Color(0xFFB9D2FF)]),
              ),
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(
                  painter: _AvatarPainter(t: _c.value * 60, talking: widget.talking, thinking: widget.thinking, listening: widget.listening),
                  size: Size(s, s),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AvatarPainter extends CustomPainter {
  final double t;
  final bool talking, thinking, listening;
  const _AvatarPainter({required this.t, required this.talking, required this.thinking, this.listening = false});

  static const _skin = Color(0xFFF1C7A8);
  static const _skinShade = Color(0xFFD9A07F);
  static const _hair = Color(0xFF3B2418);
  static const _hairLight = Color(0xFF6A4630);

  /// 1 when the eyes are open, dipping to 0 in a quick blink every few seconds.
  double get _open {
    const period = 4.3;
    final p = (t % period);
    const blinkAt = period - 0.2;
    if (p < blinkAt) return 1;
    final x = (p - blinkAt) / 0.2; // 0..1
    return (1 - math.sin(x * math.pi)).clamp(0.05, 1.0);
  }

  /// How far the lips are apart, 0 closed to 1 wide.
  double get _mouth {
    if (!talking) return 0;
    final a = math.sin(t * 13).abs() * (0.6 + 0.4 * math.sin(t * 3.1));
    return (0.18 + 0.82 * a).clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Work in a 100 x 100 picture and scale to the space.
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final breathe = math.sin(t * 1.5) * 0.45;
    final sway = math.sin(t * 0.55) * 0.012;

    // Shoulders and jacket (they breathe, the head sways a little on top).
    canvas.save();
    canvas.translate(0, breathe * 0.6);
    _body(canvas);
    canvas.restore();

    canvas.save();
    canvas.translate(0, breathe + (listening ? math.max(0.0, math.sin(t * 2.4)) * 0.9 : 0.0));
    canvas.translate(50, 78);
    canvas.rotate(sway);
    canvas.translate(-50, -78);
    _head(canvas);
    canvas.restore();

    canvas.restore();
  }

  void _body(Canvas canvas) {
    // Neck.
    final neck = Path()
      ..moveTo(43, 66)
      ..lineTo(43, 84)
      ..cubicTo(43, 90, 57, 90, 57, 84)
      ..lineTo(57, 66)
      ..close();
    canvas.drawPath(neck, Paint()..shader = const LinearGradient(colors: [_skinShade, _skin], begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(const Rect.fromLTWH(43, 66, 14, 24)));

    // Jacket.
    final jacket = Path()
      ..moveTo(0, 100)
      ..cubicTo(2, 90, 20, 83, 40, 81)
      ..lineTo(60, 81)
      ..cubicTo(80, 83, 98, 90, 100, 100)
      ..close();
    canvas.drawPath(jacket, Paint()..shader = const LinearGradient(colors: [Color(0xFF2F6FE0), Color(0xFF1A3F94)], begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(const Rect.fromLTWH(0, 80, 100, 20)));

    // Shirt, in a V.
    final shirt = Path()
      ..moveTo(41, 81)
      ..lineTo(59, 81)
      ..lineTo(50, 99)
      ..close();
    canvas.drawPath(shirt, Paint()..color = const Color(0xFFF7F9FC));
    // Neckline shadow and collar edges.
    canvas.drawPath(
      Path()
        ..moveTo(43, 81)
        ..quadraticBezierTo(50, 86.5, 57, 81),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = _skinShade.withValues(alpha: 0.7),
    );
    final lapel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF12307A).withValues(alpha: 0.75);
    canvas.drawLine(const Offset(41, 81), const Offset(50, 99), lapel);
    canvas.drawLine(const Offset(59, 81), const Offset(50, 99), lapel);
  }

  void _head(Canvas canvas) {
    // Hair behind the head, falling to the shoulders.
    final back = Path()
      ..moveTo(50, 12)
      ..cubicTo(26, 12, 22, 36, 23, 58)
      ..cubicTo(23.5, 70, 20, 78, 25, 87)
      ..cubicTo(32, 90, 38, 86, 40, 80)
      ..lineTo(60, 80)
      ..cubicTo(62, 86, 68, 90, 75, 87)
      ..cubicTo(80, 78, 76.5, 70, 77, 58)
      ..cubicTo(78, 36, 74, 12, 50, 12)
      ..close();
    canvas.drawPath(back, Paint()..shader = const LinearGradient(colors: [_hairLight, _hair], begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(const Rect.fromLTWH(20, 12, 60, 80)));

    // Ears.
    final ear = Paint()..color = _skinShade;
    canvas.drawOval(Rect.fromCenter(center: const Offset(29.2, 49), width: 3.6, height: 7), ear);
    canvas.drawOval(Rect.fromCenter(center: const Offset(70.8, 49), width: 3.6, height: 7), ear);

    // Face: a soft oval with a gentle jaw.
    final face = Path()
      ..moveTo(30, 44)
      ..cubicTo(30, 26, 40, 22, 50, 22)
      ..cubicTo(60, 22, 70, 26, 70, 44)
      ..cubicTo(70, 62, 62, 76, 50, 76)
      ..cubicTo(38, 76, 30, 62, 30, 44)
      ..close();
    canvas.drawPath(
      face,
      Paint()..shader = const RadialGradient(center: Alignment(0, -0.15), radius: 0.85, colors: [Color(0xFFF8D9BF), _skin, Color(0xFFE3AF8C)], stops: [0.0, 0.6, 1.0]).createShader(const Rect.fromLTWH(30, 22, 40, 54)),
    );

    // Cheeks.
    final blush = Paint()..color = const Color(0xFFE98A86).withValues(alpha: 0.22)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);
    canvas.drawCircle(const Offset(36.5, 58), 4.2, blush);
    canvas.drawCircle(const Offset(63.5, 58), 4.2, blush);

    // Fringe, swept to one side.
    final fringe = Path()
      ..moveTo(29, 46)
      ..cubicTo(26, 22, 42, 13, 53, 14)
      ..cubicTo(66, 15, 75, 26, 71, 46)
      ..cubicTo(69, 36, 62, 29, 52, 28)
      ..cubicTo(42, 28, 34, 35, 29, 46)
      ..close();
    canvas.drawPath(fringe, Paint()..shader = const LinearGradient(colors: [_hairLight, _hair], begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(const Rect.fromLTWH(26, 13, 48, 34)));
    // A soft highlight along the hair.
    canvas.drawPath(
      Path()
        ..moveTo(36, 24)
        ..quadraticBezierTo(46, 17, 58, 19),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.8),
    );

    _brows(canvas);
    _eyes(canvas);
    _nose(canvas);
    _mouthPaint(canvas);
  }

  void _brows(Canvas canvas) {
    final lift = (thinking ? 1.6 : 0.0) + (listening ? 0.8 : 0.0) + (talking ? math.sin(t * 5) * 0.35 : 0.0);
    final brow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round
      ..color = _hair.withValues(alpha: 0.9);
    canvas.drawPath(
      Path()
        ..moveTo(35, 43.5 - lift)
        ..quadraticBezierTo(40.5, 40.3 - lift, 46, 42.6 - lift * 0.5),
      brow,
    );
    canvas.drawPath(
      Path()
        ..moveTo(54, 42.6 - lift * 0.5)
        ..quadraticBezierTo(59.5, 40.3 - lift, 65, 43.5 - lift),
      brow,
    );
  }

  void _eyes(Canvas canvas) {
    final gx = thinking ? 1.1 : (listening ? math.sin(t * 0.9) * 0.2 : math.sin(t * 0.7) * 0.9 + math.sin(t * 1.9) * 0.25);
    final gy = thinking ? -1.0 : (listening ? 0.1 : math.cos(t * 0.5) * 0.45);
    final open = _open;
    for (final cx in const [41.0, 59.0]) {
      const cy = 49.5;
      const rx = 4.7;
      final ry = 3.05 * open;
      final eye = Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2);
      final shape = Path()..addOval(eye);

      canvas.save();
      canvas.clipPath(shape);
      canvas.drawRect(eye.inflate(1), Paint()..color = const Color(0xFFFDFCFB));
      // Iris, pupil and the small light that makes the eye look alive.
      final c = Offset(cx + gx, cy + gy);
      canvas.drawCircle(c, 2.55, Paint()..shader = const RadialGradient(colors: [Color(0xFF9A6A3C), Color(0xFF4B2D16)]).createShader(Rect.fromCircle(center: c, radius: 2.55)));
      canvas.drawCircle(c, 1.05, Paint()..color = const Color(0xFF140B06));
      canvas.drawCircle(c + const Offset(0.8, -0.9), 0.62, Paint()..color = Colors.white.withValues(alpha: 0.95));
      canvas.restore();

      // The lid line and lashes.
      final lid = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF2A160C);
      canvas.drawArc(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: math.max(ry * 2, 0.8)), math.pi, math.pi, false, lid);
      final outer = cx < 50 ? -1.0 : 1.0;
      canvas.drawLine(Offset(cx + outer * (rx - 0.2), cy - ry * 0.4), Offset(cx + outer * (rx + 1.4), cy - ry * 0.4 - 0.9), lid..strokeWidth = 0.75);
      // A soft crease above the eye.
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx, cy - 1.2), width: rx * 2 + 1.2, height: 7.2 * math.max(open, 0.5)),
        math.pi * 1.1,
        math.pi * 0.8,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.55
          ..color = _skinShade.withValues(alpha: 0.55),
      );
    }
  }

  void _nose(Canvas canvas) {
    canvas.drawPath(
      Path()
        ..moveTo(49.2, 52)
        ..quadraticBezierTo(47.6, 59, 47.4, 61.4)
        ..quadraticBezierTo(50, 63, 52.6, 61.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..strokeCap = StrokeCap.round
        ..color = _skinShade.withValues(alpha: 0.85),
    );
    canvas.drawCircle(const Offset(48.6, 62), 0.45, Paint()..color = const Color(0xFF8A5A44).withValues(alpha: 0.55));
    canvas.drawCircle(const Offset(51.4, 62), 0.45, Paint()..color = const Color(0xFF8A5A44).withValues(alpha: 0.55));
  }

  void _mouthPaint(Canvas canvas) {
    const cy = 68.6;
    final m = _mouth;
    final lipPaint = Paint()..color = const Color(0xFFC96370);
    final drop = m * 4.6; // how far the lower lip falls
    if (m > 0.02) {
      // The inside of the mouth, with a hint of teeth along the top.
      final inside = Path()
        ..moveTo(44.6, cy)
        ..quadraticBezierTo(50, cy - 0.7, 55.4, cy)
        ..quadraticBezierTo(50, cy + drop + 1.4, 44.6, cy)
        ..close();
      canvas.drawPath(inside, Paint()..color = const Color(0xFF5B1F29));
      canvas.save();
      canvas.clipPath(inside);
      canvas.drawRect(Rect.fromLTWH(45, cy - 0.2, 10, math.min(1.4, drop * 0.5 + 0.3)), Paint()..color = const Color(0xFFFBF7F3));
      canvas.restore();
    }
    // Upper lip: the corners sit a little higher than the middle, which is what makes it a smile.
    canvas.drawPath(
      Path()
        ..moveTo(43.8, cy - 0.7)
        ..quadraticBezierTo(47, cy - 1.7, 50, cy - 0.7)
        ..quadraticBezierTo(53, cy - 1.7, 56.2, cy - 0.7)
        ..quadraticBezierTo(50, cy + 0.9 - (m > 0.02 ? 0.4 : 0), 43.8, cy - 0.7)
        ..close(),
      lipPaint,
    );
    // Lower lip.
    canvas.drawPath(
      Path()
        ..moveTo(44.6, cy - 0.1)
        ..quadraticBezierTo(50, cy + 3.3 + drop, 55.4, cy - 0.1)
        ..quadraticBezierTo(50, cy + 0.8 + drop * 0.9, 44.6, cy - 0.1)
        ..close(),
      Paint()..color = const Color(0xFFD9767F),
    );
    // Small smile lines at the corners.
    final corner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..strokeCap = StrokeCap.round
      ..color = _skinShade;
    canvas.drawPath(Path()..moveTo(43.2, cy - 1.5)..quadraticBezierTo(42.9, cy - 0.3, 44, cy + 0.3), corner);
    canvas.drawPath(Path()..moveTo(56.8, cy - 1.5)..quadraticBezierTo(57.1, cy - 0.3, 56, cy + 0.3), corner);
  }

  @override
  bool shouldRepaint(_AvatarPainter o) => o.t != t || o.talking != talking || o.thinking != thinking || o.listening != listening;
}
