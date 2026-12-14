import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../biometric.dart';
import '../liquid_widgets.dart';
import '../motion.dart';
import '../repo.dart';
import '../data.dart';
import '../guide.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets.dart';
import 'settings_extra.dart' show openLegalPage;

void _enter(BuildContext context) {
  GuideStore.pendingTour = true; // the welcome tour shows once, on the first visit
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const Shell()), (r) => false);
}

/// Sign in, laid out like Claude's: the name at the top, a quiet animation in the middle, and the ways to continue at the bottom.
class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key});

  void _email(BuildContext context) => showSheet(context, _EmailForm(onDone: () async {
        Navigator.pop(context);
        await offerFingerprint(context);
        if (context.mounted) _enter(context);
      }));

  /// Signs in with the fingerprint saved earlier.
  Future<void> _fingerprint(BuildContext context) async {
    try {
      if (await Biometric.signIn() && context.mounted) _enter(context);
    } catch (e) {
      if (context.mounted) showMsg(context, e.toString().replaceFirst('Exception: ', ''));
    }
  }

  /// Google and Apple need the real sign-in service. With sample data they go straight in; against a server they say so.
  void _social(BuildContext context, String provider) {
    if (usingServer && !dummyLogin) {
      showMsg(context, '$provider sign-in is not connected yet. Use your email for now.');
    } else {
      _enter(context);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Stack(children: [
          const Positioned.fill(child: LiquidBackdrop()),
          SafeArea(
            child: Column(children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 0, 0),
                  child: IconButton(tooltip: 'Back', onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Icons.arrow_back_rounded, color: C.text)),
                ),
              ),
              const SizedBox(height: 8),
              Text('ViewRec', key: const ValueKey('signin_name'), style: TextStyle(fontSize: 46, fontWeight: FontWeight.w800, letterSpacing: -1.8, color: C.text)).reveal(context, 0, 0.1),
              const SizedBox(height: 8),
              Text('Customer reviews, in their own voice.', style: TextStyle(fontSize: 15.5, color: C.muted, height: 1.4)).reveal(context, 1, 0.1),
              const Expanded(child: _Scene()),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Column(children: [
                  FutureBuilder<bool>(
                    future: Biometric.enabled,
                    builder: (context, snap) => snap.data == true
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _ProviderButton(
                              key: const ValueKey('signin_fingerprint'),
                              label: 'Sign in with fingerprint',
                              leading: Icon(Icons.fingerprint_rounded, size: 26, color: C.dark ? Colors.black : Colors.white),
                              background: C.primary,
                              foreground: C.dark ? Colors.black : Colors.white,
                              onTap: () => _fingerprint(context),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  // Google and Apple sign-in are not connected on the website yet, so the store build leaves them out. Email sign-in is the way in.
                  if (!launchMode)
                    _ProviderButton(
                      key: const ValueKey('signin_google'),
                      label: 'Continue with Google',
                      leading: const _GoogleG(),
                      background: C.dark ? C.surface : Colors.white,
                      foreground: C.text,
                      border: C.border,
                      onTap: () => _social(context, 'Google'),
                    ),
                  if (!launchMode) ...[
                    const SizedBox(height: 12),
                    _ProviderButton(
                      key: const ValueKey('signin_apple'),
                      label: 'Continue with Apple',
                      leading: Icon(Icons.apple, size: 24, color: C.dark ? Colors.black : Colors.white),
                      background: C.dark ? Colors.white : Colors.black,
                      foreground: C.dark ? Colors.black : Colors.white,
                      onTap: () => _social(context, 'Apple'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _ProviderButton(
                    key: const ValueKey('signin_email'),
                    label: 'Continue with email',
                    leading: Icon(Icons.mail_outline_rounded, size: 22, color: C.text),
                    background: Colors.transparent,
                    foreground: C.text,
                    border: C.border,
                    onTap: () => _email(context),
                  ),
                  const SizedBox(height: 16),
                  Text.rich(
                    TextSpan(style: TextStyle(fontSize: 12, color: C.muted, height: 1.4), children: [
                      const TextSpan(text: 'By continuing you agree to our '),
                      TextSpan(text: 'Terms', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700), recognizer: TapGestureRecognizer()..onTap = () => openLegalPage(context, 'terms')),
                      const TextSpan(text: ' and '),
                      TextSpan(text: 'Privacy Policy', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700), recognizer: TapGestureRecognizer()..onTap = () => openLegalPage(context, 'privacy')),
                      const TextSpan(text: '.'),
                    ]),
                    textAlign: TextAlign.center,
                  ),
                ]),
              ).reveal(context, 2, 0.1),
            ]),
          ),
        ]),
      );
}

/// After a first sign-in with a password: offers to use the fingerprint next time. Asked once per sign-in, and only when the phone has one set up.
Future<void> offerFingerprint(BuildContext context) async {
  if (!await Biometric.available || await Biometric.enabled) return;
  if (!context.mounted) return;
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(Icons.fingerprint_rounded, size: 40, color: C.primary),
      title: const Text('Use your fingerprint next time?'),
      content: const Text('Sign in with a touch instead of typing your password. Your password is never stored on the phone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Turn on')),
      ],
    ),
  );
  if (yes == true) {
    final ok = await Biometric.enable();
    if (context.mounted && !ok) showMsg(context, 'Fingerprint sign-in was not turned on.');
  }
}

/// Email and password. With sample data any email and password go in; against a server the server decides.
class _EmailForm extends StatefulWidget {
  final Future<void> Function() onDone;
  const _EmailForm({required this.onDone});
  @override
  State<_EmailForm> createState() => _EmailFormState();
}

class _EmailFormState extends State<_EmailForm> {
  final email = TextEditingController(text: 'demo@viewrec.com');
  final password = TextEditingController(text: 'password');
  bool busy = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      try {
        await repo.signIn(email.text, password.text);
      } catch (_) {
        // While the servers are not live the sign-in is a demo: it lets anyone in, and uses the server only if it happens to answer.
        if (!dummyLogin) rethrow;
      }
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H2('Continue with email'),
        const SizedBox(height: 14),
        Field('Email', controller: email, keyboard: TextInputType.emailAddress),
        Field('Password', controller: password),
        Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => showMsg(context, 'Reset link sent'), child: const Text('Forgot password?'))),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(error!, key: const ValueKey('signin_error'), style: const TextStyle(color: Color(0xFFE5484D), fontSize: 13.5, fontWeight: FontWeight.w600)),
          ),
        const SizedBox(height: 4),
        AppButton(busy ? 'Signing in…' : 'Sign in', onTap: busy ? null : _go),
      ]);
}

class _ProviderButton extends StatelessWidget {
  final String label;
  final Widget leading;
  final Color background, foreground;
  final Color? border;
  final VoidCallback onTap;
  const _ProviderButton({super.key, required this.label, required this.leading, required this.background, required this.foreground, this.border, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: ExcludeSemantics(
          child: Pressable(
            onTap: onTap,
            child: Container(
              height: 56,
              width: double.infinity,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(999),
                border: border == null ? null : Border.all(color: border!),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                leading,
                const SizedBox(width: 12),
                Text(label, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: foreground)),
              ]),
            ),
          ),
        ),
      );
}

/// The four colours of Google's G, drawn so no image file is needed.
class _GoogleG extends StatelessWidget {
  const _GoogleG();
  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => const SweepGradient(
          colors: [Color(0xFF4285F4), Color(0xFF34A853), Color(0xFFFBBC05), Color(0xFFEA4335), Color(0xFF4285F4)],
          stops: [0.0, 0.3, 0.55, 0.8, 1.0],
        ).createShader(r),
        blendMode: BlendMode.srcIn,
        child: const Text('G', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
      );
}

/// A calm scene: a play button with rings spreading from it, and the accounts you can connect floating gently around it.
class _Scene extends StatefulWidget {
  const _Scene();
  @override
  State<_Scene> createState() => _SceneState();
}

class _SceneState extends State<_Scene> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  static const _tile = 50.0;

  /// Where each icon is pushed away from its resting place, and how fast it is moving. Dragging sets the offset; letting go springs it back.
  final List<Offset> _off = List.filled(8, Offset.zero);
  final List<Offset> _vel = List.filled(8, Offset.zero);
  int? _held; // the icon under a finger
  int? _pressed;
  Size _box = Size.zero;
  bool _still = false; // "reduce motion": the icons rest on the ring and do not travel
  double _lastValue = 0; // where the controller was at the last step, so time is read from the animation and not from the wall clock
  double _time = 0; // seconds since the scene appeared
  static const _cycleSeconds = 14.0; // the controller's duration

  @override
  void initState() {
    super.initState();
    c.addListener(_step);
  }

  @override
  void dispose() {
    c.removeListener(_step);
    c.dispose();
    super.dispose();
  }

  /// How far round the ring the icons have travelled, in radians. One full turn takes about a minute, slow enough to feel calm.
  double _orbit = 0;
  static const _turnSeconds = 44.0;

  /// The ring the icons ride on, around the play button.
  double get _rx => _box.width * 0.37;
  double get _ry => math.min(_box.height * 0.40, _box.width * 0.45);

  /// Where an icon is on the ring right now: they are spaced evenly and all travel together. An icon being touched or flung is pushed away from here and springs back to it.
  Offset _home(int i) {
    final a = _orbit + i * math.pi * 2 / _spots.length;
    return Offset(_box.width / 2 + math.cos(a) * _rx, _box.height / 2 + math.sin(a) * _ry);
  }

  /// One step of the physics: springs pull icons home with a little bounce, icons push each other and the play button out of the way, and the edges bounce them back.
  void _step() {
    var dv = c.value - _lastValue;
    if (dv < 0) dv += 1;
    _lastValue = c.value;
    final dt = math.min(0.05, dv * _cycleSeconds);
    if (dt <= 0 || _box.isEmpty) return;
    _time += dt;
    if (!_still) _orbit = (_orbit + dt * math.pi * 2 / _turnSeconds) % (math.pi * 2);
    final centre = Offset(_box.width / 2, _box.height / 2);
    for (var i = 0; i < _spots.length; i++) {
      if (i == _held) continue;
      final pos = _home(i) + _off[i];
      var force = _off[i] * -16.0 - _vel[i] * 3.4; // a loose spring, so they overshoot and wobble before settling
      for (var j = 0; j < _spots.length; j++) {
        if (j == i) continue;
        final d = pos - (_home(j) + _off[j]);
        final dist = d.distance;
        if (dist < 62 && dist > 0.01) force += d / dist * (62 - dist) * 55;
      }
      final fromCentre = pos - centre;
      final cd = fromCentre.distance;
      if (cd < 76 && cd > 0.01) force += fromCentre / cd * (76 - cd) * 70; // the play button is solid too
      _vel[i] += force * dt;
      var next = _off[i] + _vel[i] * dt;
      // The edges of the scene bounce an icon back.
      final p = _home(i) + next;
      final minX = _tile / 2, maxX = _box.width - _tile / 2, minY = _tile / 2, maxY = _box.height - _tile / 2;
      var v = _vel[i];
      if (p.dx < minX || p.dx > maxX) {
        next = Offset(next.dx - (p.dx - p.dx.clamp(minX, maxX)), next.dy);
        v = Offset(-v.dx * 0.55, v.dy);
      }
      if (p.dy < minY || p.dy > maxY) {
        next = Offset(next.dx, next.dy - (p.dy - p.dy.clamp(minY, maxY)));
        v = Offset(v.dx, -v.dy * 0.55);
      }
      _off[i] = next;
      _vel[i] = v;
    }
  }

  static const _spots = <(String, double, double, double, Color)>[
    // account, x (-1..1), y (-1..1), phase, brand colour
    ('fb', -0.72, -0.35, 0.00, Color(0xFF1877F2)),
    ('ig', 0.74, -0.55, 0.125, Color(0xFFE1306C)),
    ('yt', -0.62, 0.55, 0.25, Color(0xFFFF0033)),
    ('google', 0.68, 0.45, 0.375, Color(0xFF34A853)),
    ('li', -0.12, -0.80, 0.5, Color(0xFF0A66C2)),
    ('tt', 0.10, 0.82, 0.625, Color(0xFF111111)),
    ('pin', -0.95, 0.10, 0.75, Color(0xFFE60023)),
    ('web', 0.97, -0.05, 0.875, Color(0xFF6C5CE7)),
  ];

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    _still = still;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      _box = Size(w, h);
      return AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final t = still ? 0.15 : c.value;
          final n = _spots.length;
          double ang(int i) => _orbit + i * math.pi * 2 / n;
          // Draw the far icons first, so the near ones pass in front of them.
          final order = List<int>.generate(n, (i) => i)..sort((a, b) => math.sin(ang(a)).compareTo(math.sin(ang(b))));
          final ms = (_time * 1000).round();
          return Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: CustomPaint(painter: _Rings(t, C.primary, _rx, _ry, _orbit))),
            for (final i in order)
              Builder(builder: (context) {
                final k = _spots[i];
                final bob = still ? 0.0 : math.sin((t + k.$4) * math.pi * 2) * 3.2;
                final held = _pressed == i;
                // A little depth: icons on the far side of the ring are smaller and fainter. They also fade in one after another on arrival.
                final depth = still ? 0.6 : (math.sin(ang(i)) + 1) / 2;
                final appear = Curves.easeOut.transform(((ms - 300 - i * 120) / 800).clamp(0.0, 1.0));
                return Positioned(
                  left: _home(i).dx - _tile / 2 + _off[i].dx,
                  top: _home(i).dy - _tile / 2 + _off[i].dy + bob,
                  // Pick an icon up and drag it about. Let go and it springs home, bumping into the others on the way.
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (_) => setState(() => _pressed = i),
                    onPanStart: (_) {
                      _held = i;
                      _vel[i] = Offset.zero;
                      HapticFeedback.selectionClick();
                    },
                    onPanUpdate: (d) {
                      _off[i] += d.delta;
                      _vel[i] = d.delta * 60; // so a flick carries on after the finger lifts
                    },
                    onPanEnd: (d) {
                      _held = null;
                      _vel[i] = d.velocity.pixelsPerSecond * 0.6;
                      setState(() => _pressed = null);
                    },
                    onPanCancel: () {
                      _held = null;
                      setState(() => _pressed = null);
                    },
                    child: Opacity(
                      opacity: ((0.88 + 0.12 * depth) * appear).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: (0.9 + 0.1 * depth) * (0.9 + 0.1 * appear),
                        child: AnimatedScale(
                          scale: held ? 1.14 : 1,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          child: Transform.rotate(
                            angle: (still ? 0 : math.sin((t + k.$4) * math.pi * 2) * 0.02) + (_vel[i].dx / 4000).clamp(-0.4, 0.4),
                            child: _AccountBubble(icon: platforms.firstWhere((p) => p.id == k.$1).icon, color: k.$5),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            Center(
              child: IgnorePointer(
                child: Container(
                  width: 190,
                  height: 190,
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [C.primary.withValues(alpha: 0.13), C.primary.withValues(alpha: 0)])),
                ),
              ),
            ),
            Center(
              child: Transform.scale(
                scale: 1 + math.sin(t * math.pi * 2) * 0.016,
                child: Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: C.gradBlue),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.2),
                    boxShadow: [BoxShadow(color: C.primary.withValues(alpha: 0.28 + math.sin(t * math.pi * 2) * 0.06), blurRadius: 30, spreadRadius: 1, offset: const Offset(0, 10))],
                  ),
                  child: const Icon(Icons.play_arrow_rounded, size: 42, color: Colors.white),
                ),
              ),
            ),
          ]);
        },
      );
    });
  }
}

/// One account you can connect, on the same soft glass tile the testimonial cards used.
class _AccountBubble extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _AccountBubble({required this.icon, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: C.dark ? Colors.white.withValues(alpha: 0.09) : Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.dark ? Colors.white.withValues(alpha: 0.16) : Colors.white),
          // A soft glow in the account's own colour under each tile, so the ring reads as alive and not as grey boxes.
          boxShadow: [BoxShadow(color: color.withValues(alpha: C.dark ? 0.22 : 0.2), blurRadius: 18, offset: const Offset(0, 7))],
        ),
        child: Icon(icon, size: 26, color: color == const Color(0xFF111111) && C.dark ? Colors.white : color),
      );
}

class _Rings extends CustomPainter {
  final double t;
  final Color color;
  final double rx, ry;
  final double orbit;
  _Rings(this.t, this.color, [this.rx = 0, this.ry = 0, this.orbit = 0]);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    // The path the icons travel along, drawn very faintly.
    if (rx > 0 && ry > 0) {
      final ring = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
      canvas.drawOval(ring, Paint()..style = PaintingStyle.stroke..strokeWidth = 0.8..color = color.withValues(alpha: 0.08));
      // A soft light that travels round the ring with the icons: a bright head and a long fading tail.
      canvas.drawOval(
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.5)], stops: const [0.5, 1.0], transform: GradientRotation(orbit - 0.25)).createShader(ring),
      );
    }
    final max = math.min(size.width, size.height) * 0.5;
    // Two soft rings drift outward, one every seven seconds, and fade as they go.
    for (var i = 0; i < 2; i++) {
      final p = (t * 2 + i / 2) % 1.0;
      final e = Curves.easeOut.transform(p);
      canvas.drawCircle(c, 40 + e * (max - 40), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.1..color = color.withValues(alpha: (1 - p) * (1 - p) * 0.15));
    }
  }

  @override
  bool shouldRepaint(_Rings o) => o.t != t || o.color != color || o.rx != rx || o.ry != ry || o.orbit != orbit;
}
