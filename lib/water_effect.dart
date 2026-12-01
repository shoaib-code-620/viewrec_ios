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

  /// The rolling wave: a big crest that runs along the bar to a wall, climbs up the rounded end, turns over and rolls back, a little smaller each time.
  double rollX = 0.5; // where the crest is, 0 at the left wall and 1 at the right
  double rollV = 0; // fraction of the bar per second; the sign is the way it is running
  double rollA = 0; // how tall it is, in px
  double get rollDir => rollV >= 0 ? 1 : -1;

  void _startRoll(double dir, double height, double from) {
    if (rollA > height * 0.6) return; // one is already running
    rollX = from;
    rollV = dir * 0.5;
    rollA = height.clamp(6.0, 22.0);
  }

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
    if (dx.abs() > 4) _startRoll(dx > 0 ? 1 : -1, 6 + dx.abs() * 0.5, x.clamp(0.1, 0.9));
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
    // Tipping the phone sends a crest running to the low end.
    if (_angleV.abs() > 1.0) _startRoll(_angleV > 0 ? 1 : -1, 9 + _angleV.abs() * 4.0, _angleV > 0 ? 0.3 : 0.7);
    // The rolling wave: it runs to a wall, climbs it, turns round and comes back, losing a little height each time.
    if (rollA > 0.35) {
      rollX += rollV * dt;
      if (rollX > 0.96 || rollX < 0.04) {
        rollX = rollX.clamp(0.04, 0.96);
        rollV = -rollV * 0.92;
        rollA *= 0.8;
        _splash(rollX > 0.5, rollA * 5);
      }
      rollA *= math.exp(-0.28 * dt);
    } else {
      rollA = 0;
      rollV = 0;
    }
    // The walls: the water cannot climb past them. It loses a good part of its speed, throws a splash and rolls back.
    if (_angle > _maxTilt || _angle < -_maxTilt) {
      final right = _angle > 0;
      final hit = _angleV.abs();
      _angle = _maxTilt * (right ? 1 : -1);
      _angleV = -_angleV * 0.42;
      _splash(right, hit * 20);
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
      final push = -accel * u * 9.0;
      _vel[i] += (stiff * (l + r - 2 * height[i]) - damp * _vel[i] + push) * dt;
    }
    for (var i = 0; i < n; i++) {
      height[i] = (height[i] + _vel[i] * dt).clamp(-9.0, 9.0);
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

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    const n = _WaterEffectState.n;
    final t = s.time;
    // About 40% of the bar is water. Like water in a cylinder, the amount stays the same: tipping raises one end and lowers the other around the middle.
    final base = h * 0.58;
    final tiltPx = s.angle * h * 0.5;
    final tilt = s.angle.abs().clamp(0.0, 1.0);
    final upSide = s.angle >= 0 ? 1.0 : -1.0;
    // How far a wave arriving at each wall rides up it. The bar's ends are half circles, so the water follows the curve up and around the corner,
    // hangs there for a moment at the top, then falls back as the wave leaves.
    final surgeLeft = math.max(0.0, -s.height[0]) * 2.1;
    final surgeRight = math.max(0.0, -s.height[n - 1]) * 2.1;
    final rollPx = s.rollX * w, rollA = s.rollA, rollDir = s.rollDir;
    final rollSigma = 18 + rollA * 0.9;

    List<Offset> line(double lift, double ampScale, bool flip, double phase, double wallScale, double rollScale, double rollBehind) {
      final out = <Offset>[];
      for (var i = 0; i < n; i++) {
        final x0 = w * i / (n - 1);
        final u = i / (n - 1) - 0.5;
        final sim = s.height[flip ? n - 1 - i : i];
        // Ocean swell: two long waves running in opposite directions. Each point travels in a small circle, so troughs are rounded and crests sharper than a plain sine.
        final th1 = x0 / 150 * math.pi * 2 - t * 1.05 + phase;
        final th2 = x0 / 64 * math.pi * 2 + t * 1.6 + phase * 1.7;
        final a1 = 3.4 * ampScale, a2 = 1.5 * ampScale;
        final swell = a1 * math.sin(th1) + a2 * math.sin(th2);
        final shift = 0.75 * (a1 * math.cos(th1) + a2 * math.cos(th2));
        final dLeft = x0, dRight = w - x0;
        // The rolling crest: a bump that leans the way it is running, so its front curls over like a wave in a cylinder.
        final gx = (x0 - (rollPx - rollDir * rollBehind)) / rollSigma;
        final g = rollA > 0 ? math.exp(-gx * gx) : 0.0;
        final crest = rollA * rollScale * g;
        // The ride up each wall: from the tilt on the low side, and from any wave that has reached it.
        // When the rolling crest reaches a wall it rides right up the rounded end.
        final climbLeft = (upSide < 0 ? tilt * 20 : 0) + surgeLeft + rollA * rollScale * 1.7 * math.max(0.0, 1 - rollPx / 90);
        final climbRight = (upSide > 0 ? tilt * 20 : 0) + surgeRight + rollA * rollScale * 1.7 * math.max(0.0, 1 - (w - rollPx) / 90);
        final wall = -wallScale * (climbLeft * math.exp(-dLeft / 17) + climbRight * math.exp(-dRight / 17));
        // The far end dips a little as the water leaves it.
        final dip = tilt * 4.5 * math.exp(-(upSide > 0 ? dLeft : dRight) / 24);
        final y = base + lift - tiltPx * u + wall + dip + sim * (flip ? 0.7 : 1.0) - swell - crest;
        // The points near the crest are pushed forward, which is what makes the crest hang over and curl.
        final x = (x0 + shift + rollDir * 3.1 * crest).clamp(0.0, w);
        out.add(Offset(x, y.clamp(h * 0.08, h - 1.5)));
      }
      out.first = Offset(0, out.first.dy);
      out.last = Offset(w, out.last.dy);
      return out;
    }

    final front = line(0, 1.0, false, 0, 1.0, 1.0, 0);
    final back = line(-3.4, 0.85, true, 2.1, 0.8, 0.7, 14);

    // A clean, calm palette: a pale far wave behind a stronger near one.
    final far = dark ? const Color(0xFF2B9AD8) : const Color(0xFF7CCBF2);
    final near = dark ? const Color(0xFF1F7FC4) : const Color(0xFF2E9FE0);
    final deep = dark ? const Color(0xFF0F5A9C) : const Color(0xFF1B7FC8);
    final rect = Rect.fromLTWH(0, h * 0.08, w, h * 0.92);

    canvas.drawPath(
      _curve(back, w, h),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [far.withValues(alpha: dark ? 0.5 : 0.62), far.withValues(alpha: dark ? 0.36 : 0.44)]).createShader(rect),
    );
    final body = _curve(front, w, h);
    canvas.drawPath(
      body,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [near.withValues(alpha: dark ? 0.9 : 0.92), deep.withValues(alpha: dark ? 0.96 : 0.96)]).createShader(rect),
    );

    // Just the edge of the near wave, in a lighter tone: no straight highlights, no dots.
    final edge = Path()..moveTo(front.first.dx, front.first.dy);
    for (var i = 1; i < front.length - 1; i++) {
      final m = Offset((front[i].dx + front[i + 1].dx) / 2, (front[i].dy + front[i + 1].dy) / 2);
      edge.quadraticBezierTo(front[i].dx, front[i].dy, m.dx, m.dy);
    }
    edge.lineTo(front.last.dx, front.last.dy);
    canvas.drawPath(edge, Paint()..style = PaintingStyle.stroke..strokeWidth = 3.2..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2)..color = Colors.white.withValues(alpha: dark ? 0.22 : 0.4));
    canvas.drawPath(edge, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.1..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..color = Colors.white.withValues(alpha: dark ? 0.55 : 0.85));
  }

  @override
  bool shouldRepaint(_WaterPainter o) => o.dark != dark;
}
