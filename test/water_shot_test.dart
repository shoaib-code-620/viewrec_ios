import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/liquid_bar.dart';
import 'package:viewrec/theme.dart';
import 'package:viewrec/water_effect.dart';

void main() {
  testWidgets('water shots', (t) async {
    final sensor = StreamController<(double, double)>.broadcast();
    PhoneTilt.source = () => sensor.stream;
    C.special = true;
    C.dark = false;
    final key = GlobalKey();
    t.view.physicalSize = const Size(1080, 400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(dark: false),
        home: Scaffold(
          backgroundColor: const Color(0xFFEAF1FB),
          body: Align(alignment: Alignment.bottomCenter, child: LiquidNavBar(selected: 0, children: [for (var i = 0; i < 5; i++) const Expanded(child: SizedBox())])),
        ),
      ),
    ));
    Future<void> shot(String name) => t.runAsync(() async {
          final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 3);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          File('build/shots/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
    sensor.add((0, 9.8));
    await t.pump(const Duration(seconds: 1));
    for (var i = 0; i < 20; i++) { await t.pump(const Duration(milliseconds: 100)); }
    await shot('water_rest');
    sensor.add((-4.0, 9.0)); // right edge down
    for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 100)); }
    await shot('water_tilt_early');
    for (var i = 0; i < 10; i++) { await t.pump(const Duration(milliseconds: 100)); }
    await shot('water_tilt_mid');
    sensor.add((4.0, 9.0));
    for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 100)); }
    await shot('water_swing');
    sensor.add((0, 9.8));
    for (var i = 0; i < 25; i++) { await t.pump(const Duration(milliseconds: 100)); }
    await shot('water_settling');
    for (var i = 0; i < 30; i++) { await t.pump(const Duration(milliseconds: 100)); }
    await shot('water_calm');
    sensor.add((-5.0, 9.0));
    for (var k = 0; k < 12; k++) {
      for (var i = 0; i < 3; i++) { await t.pump(const Duration(milliseconds: 90)); }
      await shot('roll_$k');
    }
    await t.pumpWidget(const SizedBox.shrink());
    C.special = false;
  });
}
