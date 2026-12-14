import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/screens/investor.dart';
import 'package:viewrec/theme.dart';

void main() {
  testWidgets('investor shots', (t) async {
    t.view.physicalSize = const Size(780, 2600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(theme: buildTheme(dark: false), home: const Scaffold(body: InvestorScreen()))));
    await t.pump(const Duration(seconds: 2));
    Future<void> shot(String n) => t.runAsync(() async {
          final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 1);
          File('build/shots/$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
    await shot('inv_overview');
    for (final (i, name) in ['Payments', 'Benefits', 'Data room', 'Deal terms'].indexed) {
      await t.tap(find.text(name));
      await t.pump(const Duration(seconds: 1));
      await shot('inv_${i + 1}');
    }
  });
}
