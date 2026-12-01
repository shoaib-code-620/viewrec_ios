import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viewrec/guide.dart';
import 'package:viewrec/repo.dart' show dummyLogin;
import 'package:viewrec/screens/sign_in.dart';
import 'package:viewrec/shell.dart';
import 'package:viewrec/theme.dart';

void main() {
  testWidgets('Sign in has the name on top and Google, Apple and email at the bottom', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    C.special = false;
    SharedPreferences.setMockInitialValues({});
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(theme: buildTheme(dark: false), home: const SignInScreen())));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('ViewRec'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with Apple'), findsOneWidget);
    expect(find.text('Continue with email'), findsOneWidget);
    final nameY = t.getTopLeft(find.byKey(const ValueKey('signin_name'))).dy;
    final googleY = t.getTopLeft(find.byKey(const ValueKey('signin_google'))).dy;
    final emailY = t.getTopLeft(find.byKey(const ValueKey('signin_email'))).dy;
    expect(nameY, lessThan(200));
    expect(googleY, greaterThan(400));
    expect(emailY, greaterThan(googleY));
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/shots').createSync(recursive: true);
      File('build/shots/signin.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    await t.tap(find.text('Continue with Google'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Add your customers'), findsOneWidget, reason: 'first sign-in opens the welcome tour');
    await t.tap(find.byKey(const ValueKey('tour_skip')));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(Shell), findsOneWidget);
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });

  testWidgets('Email sign-in says what is wrong, and a good email and password go in', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    C.special = false;
    SharedPreferences.setMockInitialValues({});
    GuideStore.resetForTest();
    dummyLogin = false; // the real checks, not the demo sign-in
    addTearDown(() => dummyLogin = true);
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const SignInScreen()));
    for (var i = 0; i < 15; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.byKey(const ValueKey('signin_email')));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    // an empty password is refused with a plain message
    await t.enterText(find.byType(TextField).at(1), '');
    await t.tap(find.text('Sign in'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('signin_error')), findsOneWidget);
    expect(find.text('Enter your email and password'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(1), 'secret');
    await t.tap(find.text('Sign in'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Add your customers'), findsOneWidget, reason: 'signed in: the welcome tour opens');
    await t.tap(find.byKey(const ValueKey('tour_skip')));
    for (var i = 0; i < 120; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });

  testWidgets('while the servers are not live the sign-in is a demo: any email and even an empty password go in', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    C.special = false;
    SharedPreferences.setMockInitialValues({});
    GuideStore.resetForTest();
    expect(dummyLogin, true, reason: 'on by default');
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const SignInScreen()));
    for (var i = 0; i < 15; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.byKey(const ValueKey('signin_email')));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.enterText(find.byType(TextField).at(0), 'anyone@example.com');
    await t.enterText(find.byType(TextField).at(1), '');
    await t.tap(find.text('Sign in'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('signin_error')), findsNothing);
    expect(find.text('Add your customers'), findsOneWidget, reason: 'in, with no password');
    await t.tap(find.byKey(const ValueKey('tour_skip')));
    for (var i = 0; i < 120; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });
}
