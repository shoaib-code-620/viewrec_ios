import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/screens/embeds.dart';
import 'package:viewrec/theme.dart';

Future<void> _settle(WidgetTester t) async {
  await t.pump(const Duration(seconds: 2));
  await t.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('the New embed form stays above the keyboard: the field being typed in is never hidden', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(() {
      t.view.reset();
      t.view.resetViewInsets();
    });
    C.dark = false;
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const Scaffold(body: EmbedsScreen())));
    await _settle(t);
    await t.tap(find.text('New embed').first);
    await _settle(t);
    await t.tap(find.text('Next'));
    await _settle(t);
    await t.tap(find.text('Next'));
    await _settle(t);
    await t.tap(find.text('Got it'));
    await _settle(t);

    // A keyboard about 330 logical pixels tall comes up.
    t.view.viewInsets = const FakeViewPadding(bottom: 660);
    final password = find.byType(TextFormField).at(3);
    await _settle(t);
    await t.ensureVisible(password); // the form scrolls inside the space left above the keyboard
    await _settle(t);
    await t.tap(password);
    await _settle(t);
    final bottom = t.getRect(password).bottom;
    final keyboardTop = 1688 / 2 - 330;
    expect(bottom, lessThanOrEqualTo(keyboardTop), reason: 'the password field sits above the keyboard');

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
  });
}
