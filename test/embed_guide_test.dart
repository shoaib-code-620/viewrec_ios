import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/screens/embeds.dart';
import 'package:viewrec/theme.dart';

Future<void> _settle(WidgetTester t) async {
  await t.pump(const Duration(seconds: 2));
  await t.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('embeds: a guide, then a form with seven designs that never asks for a website login', (t) async {
    t.view.physicalSize = const Size(780, 2400);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const Scaffold(body: EmbedsScreen())));
    await _settle(t);

    expect(find.text('Copy code'), findsNothing, reason: 'nothing to copy any more');
    expect(find.text('Read the guide first'), findsOneWidget);

    await t.tap(find.text('New embed').first);
    await _settle(t);
    expect(find.text('Choose one of seven designs, a theme and a colour', skipOffstage: false), findsNothing);
    expect(find.text('Pick how it looks'), findsOneWidget);
    await t.tap(find.text('Next'));
    await _settle(t);
    expect(find.text('We never ask for your login'), findsOneWidget);
    await t.tap(find.text('Next'));
    await _settle(t);
    expect(find.text('We do the rest'), findsOneWidget);
    await t.tap(find.text('Got it'));
    await _settle(t);

    // The form: the seven designs, and no hosting login or password.
    for (final d in const ['Classic', 'Spotlight', 'Wall', 'Reels', 'Quote', 'Bubbles', 'Strip']) {
      expect(find.text(d), findsWidgets, reason: d);
    }
    expect(find.text('Hostinger'), findsNothing);
    expect(find.text('Password'), findsNothing);
    expect(find.byType(TextFormField), findsOneWidget, reason: 'only the name');

    // Creating with no name says what is missing.
    await t.ensureVisible(find.text('Create embed'));
    await t.tap(find.text('Create embed'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Give the embed a name.'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));

    // Name it and create: it joins the list.
    await t.enterText(find.byType(TextFormField).at(0), 'Contact wall');
    await t.ensureVisible(find.text('Create embed'));
    await t.tap(find.text('Create embed'));
    await t.pump(const Duration(milliseconds: 500));
    await _settle(t);
    expect(find.text('Contact wall'), findsOneWidget);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
  });
}
