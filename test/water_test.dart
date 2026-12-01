import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/liquid_bar.dart';
import 'package:viewrec/theme.dart';
import 'package:viewrec/water_effect.dart';

Widget _page() => MaterialApp(home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: LiquidNavBar(selected: 0, children: [for (var i = 0; i < 5; i++) const Expanded(child: SizedBox())]))));

void main() {
  late StreamController<(double, double)> sensor;
  setUp(() {
    sensor = StreamController<(double, double)>.broadcast();
    PhoneTilt.source = () => sensor.stream;
  });
  tearDown(() {
    C.special = false;
    sensor.close();
  });

  testWidgets('the water is in the navbar in Special mode', (t) async {
    C.special = true;
    await t.pumpWidget(_page());
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(WaterEffect), findsOneWidget);
  });

  testWidgets('and not in Light or Dark', (t) async {
    C.special = false;
    await t.pumpWidget(_page());
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(WaterEffect), findsNothing);
  });

  testWidgets('it stays out when the phone asks for reduced motion', (t) async {
    C.special = true;
    await t.pumpWidget(MediaQuery(data: const MediaQueryData(disableAnimations: true), child: _page()));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(WaterEffect), findsNothing);
  });

  testWidgets('it follows the phone: tipping right and left moves the reading both ways, and it clamps', (t) async {
    C.special = true;
    await t.pumpWidget(_page());
    sensor.add((-3.0, 9.0)); // right edge down
    await t.pump(const Duration(milliseconds: 50));
    final left = PhoneTilt.instance.value.value.roll;
    sensor.add((3.0, 9.0));
    await t.pump(const Duration(milliseconds: 50));
    final right = PhoneTilt.instance.value.value.roll;
    expect(left, greaterThan(0));
    expect(right, lessThan(0));
    sensor.add((50.0, 0.0));
    await t.pump(const Duration(milliseconds: 50));
    expect(PhoneTilt.instance.value.value.roll, -1.0, reason: 'a wild shake stays within range');
    expect(PhoneTilt.instance.live, true);
    await t.pump(const Duration(seconds: 1)); // the water keeps moving without errors
  });

  testWidgets('with no sensor it still shows, and the reading is released when the page goes', (t) async {
    PhoneTilt.source = () => Stream<(double, double)>.error(Exception('no sensor'));
    C.special = true;
    await t.pumpWidget(_page());
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(WaterEffect), findsOneWidget);
    expect(PhoneTilt.instance.live, false);
    await t.pumpWidget(const SizedBox());
    await t.pump();
    expect(PhoneTilt.instance.live, false);
  });
}
