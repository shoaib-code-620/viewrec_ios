import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/screens/embeds.dart';
import 'package:viewrec/theme.dart';

Future<void> _settle(WidgetTester t) async {
  await t.pump(const Duration(seconds: 2));
  await t.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('embeds: no code to copy; a guide, then a form that asks for the website login, a lock, and "Sent"', (t) async {
    t.view.physicalSize = const Size(780, 2400);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const Scaffold(body: EmbedsScreen())));
    await _settle(t);

    expect(find.text('Copy code'), findsNothing, reason: 'nothing to copy any more');
    expect(find.text('Read the guide first'), findsOneWidget);
    expect(find.textContaining('Sent to our team'), findsWidgets, reason: 'the existing embed shows it is with our team');

    // New embed shows the guide first: three steps, then the form.
    await t.tap(find.text('New embed').first);
    await _settle(t);
    expect(find.text('Pick how it looks'), findsOneWidget);
    await t.tap(find.text('Next'));
    await _settle(t);
    expect(find.text('Tell us where your website lives'), findsOneWidget);
    await t.tap(find.text('Next'));
    await _settle(t);
    expect(find.text('We do the rest'), findsOneWidget);
    await t.tap(find.text('Got it'));
    await _settle(t);

    // The form: wall and carousel stay, and it asks for the website login.
    expect(find.text('Wall (grid)'), findsOneWidget);
    expect(find.text('Carousel'), findsOneWidget);
    expect(find.text('Hostinger'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsWidgets);

    // Submitting with nothing filled in says what is missing.
    await t.ensureVisible(find.text('Submit'));
    await t.tap(find.text('Submit'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Give the embed a name.'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));

    // Fill it in and submit: the lock shows, then "Sent".
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), 'Contact wall');
    await t.enterText(fields.at(1), 'www.hartleyroofing.co.uk');
    await t.enterText(fields.at(2), 'owner@hartleyroofing.co.uk');
    await t.enterText(fields.at(3), 'a-password');
    await t.ensureVisible(find.text('Submit'));
    await t.tap(find.text('Submit'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Locking it up...'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Sent'), findsOneWidget);
    expect(find.textContaining('started working'), findsNothing);
    expect(find.textContaining('will start working on it'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await _settle(t);
    expect(find.text('Contact wall'), findsOneWidget);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
  });
}
