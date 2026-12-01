import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'theme.dart';

/// How the phone is tilted, shared by every water layer on screen so the sensor is read once.
/// [roll] is sideways tilt and [pitch] is forward tilt, both from -1 (fully tipped one way) to 1 (the other way); a phone lying flat reads 0.
class PhoneTilt {
  PhoneTilt._();
  static final PhoneTilt instance = PhoneTilt._();

  /// Replaced in tests so no real sensor is needed. Gives gravity as x, y (m/s²).
  static Stream<(double, double)> Function() source = () => accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).map((e) => (e.x, e.y));

  final ValueNotifier<({double roll, double pitch})> value = ValueNotifier((roll: 0, pitch: 0));
  StreamSubscription<(double, double)>? _sub;
  int _users = 0;

  /// True once a real reading has arrived. Phones with no sensor, and the web, stay false and the water just rests.
  bool live = false;

  void attach() {
    if (_users++ > 0) return;
    try {
      _sub = source().listen((g) {
        live = true;
        // Gravity x grows when the phone tips to the right; y grows when its top tips up. About 4 m/s² is a strong tilt.
        value.value = (roll: (-g.$1 / 4.5).clamp(-1.0, 1.0), pitch: (g.$2 / 9.8).clamp(-1.0, 1.0));
      }, onError: (_) {}, cancelOnError: false);
    } catch (_) {
      // No sensor: the water rests and drifts on its own.
    }
  }

  void detach() {
    if (_users == 0) return;
    if (--_users > 0) return;
    _sub?.cancel();
    _sub = null;
    live = false;
    value.value = (roll: 0, pitch: 0);
  }
}

/// An ocean captured in the navigation bar, like water in a glass cylinder lying on its side. Special mode only. Place it over the bar, clipped to the bar's shape.
/// Tipping the phone makes the whole body of water run to the low end, hit the wall, throw a splash and fall back, over and over, a little less each time.
/// Waves travel along the surface, bounce off both walls and cross each other, and a soft drop now and then keeps small ripples going while it rests.
class WaterEffect extends StatefulWidget {
  /// Lets the bar around the water touch it: a tap drops a ripple in, a finger dragged along it stirs and slops the water.
  final WaterController? controller;
  const WaterEffect({super.key, this.controller});
  @override
  State<WaterEffect> createState() => _WaterEffectState();
}

/// Handed to [WaterEffect] so touches on the bar can reach the water without the water taking the touch away from the buttons on top of it.
class WaterController {
  _WaterEffectState? _water;

  /// A finger touched down at [x] (0 at the left wall, 1 at the right): drops a ripple in.
  void touch(double x, {double strength = 1}) => _water?._poke(x, 0, strength);

  /// A finger dragged along the water at [x], moving [dx] pixels sideways: stirs it and slops the whole body of water that way.
  void drag(double x, double dx) => _water?._poke(x, dx, 0.35 + (dx.abs() / 14).clamp(0.0, 1.5));
}

class _WaterEffectState extends State<WaterEffect> with SingleTickerProviderStateMixin {
  static const int n = 80; // columns along the bar
  static const double _step = 1 / 120; // fixed simulation step, so it runs the same at any frame rate
  static const double _maxTilt = 0.9; // how far the water can climb before it meets the wall

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _acc = 0;
  double _t = 0; // seconds
  double _angle = 0, _angleV = 0; // the slope of the whole body of water
  double _roll = 0; // the sensor reading, smoothed so a jittery hand never makes the water twitch
  double _dropIn = 1.2; // seconds until the next soft drop
  final math.Random _rng = math.Random(7);
  final Float64List height = Float64List(n); // wave height in px at each column (negative is higher on screen)
  final Float64List _vel = Float64List(n);
  final ValueNotifier<int> _frame = ValueNotifier(0);

  double get angle => _angle;
  double get time => _t;

  @override
  void initState() {
    super.initState();
    PhoneTilt.instance.attach();
    widget.controller?._water = this;
    _ticker = createTicker(_tick)..start();
  }

  /// A finger on the water. [dx] is how fast it is dragged sideways, [strength] how hard it presses.
  void _poke(double x, double dx, double strength) {
    final c = (x.clamp(0.0, 1.0) * (n - 1)).round();
    for (var j = -4; j <= 4; j++) {
      final i = c + j;
      if (i < 0 || i >= n) continue;
      // A finger pushes the surface down where it presses, and the water rises either side of it.
      _vel[i] += (j.abs() <= 1 ? 1 : -0.35) * 150 * strength * (1 - j.abs() / 6);
    }
    // Dragging sideways shoves the whole body of water that way, so it runs to the far wall and slops back.
    _angleV += (-dx * 0.012).clamp(-1.2, 1.2);
  }

  @override
  void dispose() {
    if (widget.controller?._water == this) widget.controller?._water = null;
    _ticker.dispose();
    PhoneTilt.instance.detach();
    _frame.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (dt <= 0) return;
    _acc += dt;
    var guard = 0;
    while (_acc >= _step && guard++ < 8) {
      _acc -= _step;
      _advance(_step);
    }
    _frame.value++;
  }

  /// A splash where the water meets a wall: it climbs the wall and sends a wave back across.
  void _splash(bool right, double strength) {
    for (var j = 0; j < 9; j++) {
      final i = right ? n - 1 - j : j;
      _vel[i] -= strength * (1 - j / 9);
    }
  }

  void _advance(double dt) {
    _t += dt;
    final tilt = PhoneTilt.instance;
    // Smooth the reading, then the whole body of water chases the new level on a loose spring: it overshoots and sloshes to and fro.
    final raw = tilt.live ? tilt.value.value.roll : 0.0;
    _roll += (raw - _roll) * (1 - math.exp(-dt * 6));
    final target = tilt.live ? _roll * 0.7 : 0.0;
    const omega = 8.0; // about one and a quarter swings a second
    final accel = omega * omega * (target - _angle) - 1.5 * _angleV;
    _angleV += accel * dt;
    _angle += _angleV * dt;
    // The walls: the water cannot climb past them. It loses a good part of its speed, throws a splash and rolls back.
    if (_angle > _maxTilt || _angle < -_maxTilt) {
      final right = _angle > 0;
      final hit = _angleV.abs();
      _angle = _maxTilt * (right ? 1 : -1);
      _angleV = -_angleV * 0.42;
      _splash(right, hit * 12);
    }

    // A soft drop now and then, so ripples are always travelling somewhere.
    _dropIn -= dt;
    if (_dropIn <= 0) {
      _dropIn = 2.0 + _rng.nextDouble() * 2.4;
      final c = 6 + _rng.nextInt(n - 12);
      for (var j = -2; j <= 2; j++) {
        _vel[c + j] += 70.0 * (1 - j.abs() / 3);
      }
    }

    // Waves: each column is pulled toward its neighbours, so a bump travels along the surface, and bounces off the walls at both ends.
    const stiff = 2600.0; // wave speed: about 55 columns a second, or a bar-width in a little over a second
    const damp = 0.75; // a little friction, so ripples last a few seconds and then rest
    final last = n - 1;
    for (var i = 0; i < n; i++) {
      final l = height[i == 0 ? 0 : i - 1];
      final r = height[i == last ? last : i + 1];
      final u = i / last - 0.5;
      // The body of water being shoved sideways pushes the surface up at one end and down at the other.
      final push = -accel * u * 5.0;
      _vel[i] += (stiff * (l + r - 2 * height[i]) - damp * _vel[i] + push) * dt;
    }
    for (var i = 0; i < n; i++) {
      height[i] = (height[i] + _vel[i] * dt).clamp(-6.0, 6.0);
    }
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(painter: _WaterPainter(this, C.dark), size: Size.infinite),
        ),
      );
}

class _WaterPainter extends CustomPainter {
  final _WaterEffectState s;
  final bool dark;
  _WaterPainter(this.s, this.dark) : super(repaint: s._frame);

  /// A smooth curve through the points, so there are no visible corners. The shape is closed along the bottom.
  static Path _curve(List<Offset> pts, double w, double h) {
    final p = Path()
      ..moveTo(0, h)
      ..lineTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = Offset((pts[i].dx + pts[i + 1].dx) / 2, (pts[i].dy + pts[i + 1].dy) / 2);
      p.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    p
      ..lineTo(pts.last.dx, pts.last.dy)
      ..lineTo(w, h)
      ..close();
    return p;
  }

  /// The surface height at [x], read off the points.
  static double _yAt(List<Offset> pts, double x) {
    if (x <= pts.first.dx) return pts.first.dy;
    for (var i = 1; i < pts.length; i++) {
      if (x <= pts[i].dx) {
        final a = pts[i - 1], b = pts[i];
        final f = b.dx == a.dx ? 0.0 : (x - a.dx) / (b.dx - a.dx);
        return a.dy + (b.dy - a.dy) * f;
      }
    }
    return pts.last.dy;
  }

  static double _hash(int n) {
    final v = math.sin(n * 12.9898 + 78.233) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    const n = _WaterEffectState.n;
    final t = s.time;
    // About 40% of the bar is water. Like water in a cylinder, the amount stays the same: tipping raises one end and lowers the other around the middle.
    final base = h * 0.56;
    final tiltPx = s.angle * h * 0.26;
    final climb = s.angle.abs().clamp(0.0, 1.0);
    final upSide = s.angle >= 0 ? 1.0 : -1.0;

    // Ocean swell: two long waves running in opposite directions, built the way real water moves (each point travels in a small circle),
    // which gives rounded troughs and sharper crests instead of a plain sine.
    List<Offset> line(double lift, double ampScale, bool flip, double phase) {
      final out = <Offset>[];
      var lastX = -1.0;
      for (var i = 0; i < n; i++) {
        final x0 = w * i / (n - 1);
        final u = i / (n - 1) - 0.5;
        final sim = s.height[flip ? n - 1 - i : i];
        final th1 = x0 / 150 * math.pi * 2 - t * 1.05 + phase;
        final th2 = x0 / 64 * math.pi * 2 + t * 1.6 + phase * 1.7;
        final th3 = x0 / 31 * math.pi * 2 - t * 2.3 + phase * 2.3;
        final a1 = 3.4 * ampScale, a2 = 1.5 * ampScale, a3 = 0.55 * ampScale;
        final swell = a1 * math.sin(th1) + a2 * math.sin(th2) + a3 * math.sin(th3);
        final shift = 0.75 * (a1 * math.cos(th1) + a2 * math.cos(th2) + a3 * math.cos(th3)); // pulls the points toward the crests
        final dWall = ((upSide > 0 ? 0.5 - u : u + 0.5) * w);
        final dFar = ((upSide > 0 ? u + 0.5 : 0.5 - u) * w);
        // The water climbs the wall on the side the phone tips toward, and dips away from the other wall.
        final wall = -climb * 7.0 * math.exp(-dWall / 22) + climb * 3.5 * math.exp(-dFar / 22);
        final y = base + lift - tiltPx * u + wall + sim * (flip ? 0.7 : 1.0) - swell;
        var x = (x0 + shift).clamp(0.0, w);
        if (x <= lastX) x = lastX + 0.01;
        lastX = x;
        out.add(Offset(x, y.clamp(h * 0.14, h - 1.5)));
      }
      out.first = Offset(0, out.first.dy);
      out.last = Offset(w, out.last.dy);
      return out;
    }

    final front = line(0, 1.0, false, 0);
    final back = line(-3.4, 0.85, true, 2.1);

    final top = dark ? const Color(0xFF58C4EE) : const Color(0xFF8EE0FF);
    final mid = dark ? const Color(0xFF2A8FD0) : const Color(0xFF38AFE6);
    final deep = dark ? const Color(0xFF0F4F8A) : const Color(0xFF1272B8);
    final rect = Rect.fromLTWH(0, h * 0.14, w, h * 0.86);

    // The far body of water: paler and see-through, so there is depth.
    canvas.drawPath(
      _curve(back, w, h),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top.withValues(alpha: dark ? 0.34 : 0.46), mid.withValues(alpha: dark ? 0.26 : 0.34)]).createShader(rect),
    );
    // The near water: bright and clear at the top, deeper and darker toward the bottom.
    final body = _curve(front, w, h);
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.28, 0.7, 1], colors: [
          top.withValues(alpha: dark ? 0.7 : 0.82),
          mid.withValues(alpha: dark ? 0.72 : 0.8),
          deep.withValues(alpha: dark ? 0.8 : 0.84),
          deep.withValues(alpha: dark ? 0.92 : 0.94),
        ]).createShader(rect),
    );

    canvas.save();
    canvas.clipPath(body);

    // Shafts of light slanting down through the water, drifting slowly.
    for (var k = 0; k < 4; k++) {
      final cx = w * (0.12 + 0.76 * ((k * 0.27 + t * 0.012) % 1.0));
      final wd = 20.0 + 14 * math.sin(t * 0.3 + k * 1.7);
      final shaft = Path()
        ..moveTo(cx - wd / 2, base - 6)
        ..lineTo(cx + wd / 2, base - 6)
        ..lineTo(cx + wd / 2 - 26, h)
        ..lineTo(cx - wd / 2 - 26, h)
        ..close();
      canvas.drawPath(
        shaft,
        Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: dark ? 0.12 : 0.22), Colors.white.withValues(alpha: 0)]).createShader(Rect.fromLTWH(cx - 40, base - 6, 80, h - base + 6)),
      );
    }

    // Light bending on the shallow floor: soft bright patches that wobble.
    final glow = Paint()
      ..color = Colors.white.withValues(alpha: dark ? 0.08 : 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    for (var k = 0; k < 5; k++) {
      final cx = w * (0.5 + 0.44 * math.sin(t * 0.21 + k * 1.9));
      final cy = h - 9 + 3 * math.sin(t * 0.5 + k * 2.3);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: 34 + 12 * math.sin(t * 0.4 + k), height: 6), glow);
    }

    // Bubbles rising and swaying, each popping at the surface.
    for (var b = 0; b < 9; b++) {
      final sx = _hash(b * 3 + 1), sp = _hash(b * 3 + 2), sz = _hash(b * 3 + 3);
      final x = w * (0.06 + 0.88 * sx) + math.sin(t * (0.8 + sp) + b) * 3.2;
      final surf = _yAt(front, x);
      final span = (h - surf - 4).clamp(8.0, h);
      final rise = ((t * (7 + 9 * sp) + b * 11.0) % (span + 6));
      final y = h - 2 - rise;
      if (y < surf + 2) continue;
      final r = 0.9 + 1.7 * sz;
      canvas.drawCircle(Offset(x, y), r, Paint()..color = Colors.white.withValues(alpha: dark ? 0.2 : 0.3));
      canvas.drawCircle(Offset(x, y), r, Paint()..style = PaintingStyle.stroke..strokeWidth = 0.7..color = Colors.white.withValues(alpha: dark ? 0.5 : 0.75));
      canvas.drawCircle(Offset(x - r * 0.3, y - r * 0.3), r * 0.28, Paint()..color = Colors.white.withValues(alpha: 0.9));
    }

    // The walls of the glass: a darker edge and a bright reflection down each side, so it reads as water held in a cylinder.
    final edge = Paint()
      ..shader = LinearGradient(colors: [Colors.black.withValues(alpha: dark ? 0.28 : 0.12), Colors.transparent, Colors.transparent, Colors.black.withValues(alpha: dark ? 0.28 : 0.12)], stops: const [0, 0.1, 0.9, 1]).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), edge);
    canvas.restore();

    // The surface: a darker underside, a soft glow and a thin bright edge.
    final line1 = Path()..moveTo(front.first.dx, front.first.dy);
    for (var i = 1; i < front.length - 1; i++) {
      final m = Offset((front[i].dx + front[i + 1].dx) / 2, (front[i].dy + front[i + 1].dy) / 2);
      line1.quadraticBezierTo(front[i].dx, front[i].dy, m.dx, m.dy);
    }
    line1.lineTo(front.last.dx, front.last.dy);
    canvas.drawPath(line1.shift(const Offset(0, 1.6)), Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..color = deep.withValues(alpha: dark ? 0.3 : 0.2));
    canvas.drawPath(line1, Paint()..style = PaintingStyle.stroke..strokeWidth = 5..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8)..color = Colors.white.withValues(alpha: dark ? 0.16 : 0.34));
    canvas.drawPath(line1, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.3..strokeCap = StrokeCap.round..color = Colors.white.withValues(alpha: dark ? 0.6 : 0.95));

    // Foam: small white flecks on the crests, more of it where the water is climbing a wall, and glints sliding along the surface.
    final foam = Paint()..color = Colors.white.withValues(alpha: dark ? 0.55 : 0.85);
    for (var i = 2; i < n - 2; i++) {
      final y = front[i].dy;
      final isCrest = y < front[i - 1].dy && y < front[i + 1].dy && y < front[i - 2].dy && y < front[i + 2].dy;
      final lift = (front[i - 2].dy + front[i + 2].dy) / 2 - y; // how sharp the crest is
      if (isCrest && lift > 0.8) {
        final r = math.min(2.0, 0.7 + lift * 0.35);
        canvas.drawOval(Rect.fromCenter(center: Offset(front[i].dx, y + 0.4), width: r * 3.2, height: r * 1.3), foam);
      }
    }
    if (climb > 0.35) {
      for (var j = 0; j < 7; j++) {
        final x = upSide > 0 ? w - 2 - _hash(j + 40) * 16 : 2 + _hash(j + 40) * 16;
        final y = _yAt(front, x) + 1 + _hash(j + 50) * 4;
        canvas.drawCircle(Offset(x, y), 0.8 + _hash(j + 60) * 1.4, foam);
      }
    }
    for (var g = 0; g < 4; g++) {
      final x = w * ((g * 0.31 + t * (0.035 + g * 0.006)) % 1.0);
      final y = _yAt(front, x);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y - 0.4), width: 10.0 + 4.0 * g, height: 1.7), const Radius.circular(1.0)), Paint()..color = Colors.white.withValues(alpha: dark ? 0.55 : 0.9));
    }
  }

  @override
  bool shouldRepaint(_WaterPainter o) => o.dark != dark;
}
