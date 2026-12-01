import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/liquid_bar.dart';
import 'package:viewrec/screens/sign_in.dart';
import 'package:viewrec/theme.dart';
import 'package:viewrec/water_effect.dart';

void main() {
  testWidgets('sign-up icons ride round the play button, and can still be picked up, dragged and flung', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const SignInScreen()));
    await t.pump(const Duration(seconds: 1));
    final icon = find.byIcon(Icons.facebook_rounded);
    final hub = t.getCenter(find.byIcon(Icons.play_arrow_rounded));
    expect(icon, findsOneWidget);

    // They travel: a few seconds later the icon is somewhere else on the ring, about as far from the play button as before.
    final first = t.getCenter(icon);
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    final later = t.getCenter(icon);
    expect((later - first).distance, greaterThan(15), reason: 'it moves round');
    expect(((later - hub).distance - (first - hub).distance).abs(), lessThan((first - hub).distance * 0.4), reason: 'it stays on the ring');

    // Pick it up: it follows the finger.
    final g = await t.startGesture(later);
    await g.moveBy(const Offset(40, 0));
    await g.moveBy(const Offset(40, 50));
    await t.pump(const Duration(milliseconds: 100));
    final dragged = t.getCenter(icon);
    expect((dragged - later).distance, greaterThan(60), reason: 'it follows the finger');
    await g.up();
    // Let go and it springs back to the ring.
    for (var i = 0; i < 200; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    final back = t.getCenter(icon);
    expect(((back - hub).distance - (first - hub).distance).abs(), lessThan((first - hub).distance * 0.4), reason: 'back on the ring after being flung');
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('touching the navbar stirs the water, and the buttons on it still work', (t) async {
    final sensor = StreamController<(double, double)>.broadcast();
    PhoneTilt.source = () => sensor.stream;
    C.special = true;
    addTearDown(() {
      C.special = false;
      sensor.close();
    });
    var taps = 0;
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(dark: false),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: LiquidNavBar(selected: 0, children: [
            for (var i = 0; i < 5; i++) Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => taps++, child: const SizedBox.expand())),
          ]),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 200));
    final bar = find.byType(LiquidNavBar);
    final c = t.getCenter(bar);
    await t.tapAt(Offset(c.dx, c.dy + 10));
    await t.pump(const Duration(milliseconds: 100));
    expect(taps, 1, reason: 'a touch still reaches the button under the water');
    final g = await t.startGesture(Offset(c.dx - 80, c.dy + 10));
    await g.moveBy(const Offset(60, 0));
    await g.moveBy(const Offset(60, 0));
    await g.up();
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(WaterEffect), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
