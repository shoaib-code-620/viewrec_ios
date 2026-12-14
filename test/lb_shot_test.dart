import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/screens/leadbeast.dart';
import 'package:viewrec/theme.dart';

void main() {
  testWidgets('leadbeast shots', (t) async {
    t.view.physicalSize = const Size(780, 2200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(theme: buildTheme(dark: false), home: const Scaffold(body: LeadBeastScreen()))));
    await t.pump(const Duration(seconds: 3));
    Future<void> shot(String n) => t.runAsync(() async {
          final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 1);
          File('build/shots/$n.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
    await shot('lb_overview');
    for (final name in ['Leads', 'Outreach', 'Inbox', 'Deals']) {
      await t.ensureVisible(find.text(name).first);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text(name).first);
      await t.pump(const Duration(seconds: 2));
      await shot('lb_$name');
    }
  });
}
