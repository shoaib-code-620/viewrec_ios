import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/screens/review_requests.dart';
import 'package:viewrec/theme.dart';
import 'package:viewrec/web_data.dart';

Future<void> _settle(WidgetTester t) async {
  await t.pump(const Duration(seconds: 2));
  await t.pump(const Duration(seconds: 1));
}

void main() {
  test('a review link reads its status from the server', () {
    final l = ReviewLink.fromJson({'id': 'rl1', 'name': 'Maya Brooks', 'contact': 'maya@example.com', 'link': 'https://viewrec.com/review/abc', 'when': 'just now', 'status': 'opened'});
    expect(l.status, 'opened');
    expect(ReviewLink.fromJson({'id': 1, 'name': 'A', 'contact': 'b', 'link': 'c'}).status, 'sent');
  });

  testWidgets('send a review link: create it, get the link and the ways to send it, and see it under Sent links', (t) async {
    t.view.physicalSize = const Size(780, 2400);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const Scaffold(body: ReviewRequestsScreen())));
    await _settle(t);
    expect(find.text('Send a review link'), findsOneWidget);
    expect(find.text('Sent links'), findsOneWidget);

    await t.tap(find.text('Send a review link'));
    await _settle(t);
    await t.enterText(find.byType(TextFormField).at(0), 'Maya Brooks');
    await t.enterText(find.byType(TextFormField).at(1), 'maya@example.com');
    await t.tap(find.text('Create link'));
    await _settle(t);
    expect(find.text('Link ready for Maya'), findsOneWidget);
    expect(find.textContaining('https://viewrec.com/review/'), findsOneWidget);
    for (final way in ['Text', 'Email', 'WhatsApp', 'Copy link']) {
      expect(find.text(way), findsOneWidget, reason: way);
    }

    // Close the sheet and look under Sent links: the new one is there, with the ones already sent.
    await t.tapAt(const Offset(20, 60));
    await _settle(t);
    await t.tap(find.text('Sent links'));
    await _settle(t);
    expect(find.text('Maya Brooks'), findsOneWidget);
    expect(find.text('Reviewed'), findsOneWidget, reason: 'one earlier link was reviewed');
    expect(find.text('Opened'), findsOneWidget);
    expect(find.text('Sent'), findsWidgets);
    await t.pump(const Duration(seconds: 6));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('a second link for the same person is refused with a clear message', (t) async {
    t.view.physicalSize = const Size(780, 2400);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const Scaffold(body: ReviewRequestsScreen())));
    await _settle(t);
    await t.tap(find.text('Send a review link'));
    await _settle(t);
    await t.enterText(find.byType(TextFormField).at(0), 'Omar Haddad');
    await t.enterText(find.byType(TextFormField).at(1), '+44 7700 900123');
    await t.tap(find.text('Create link'));
    await _settle(t);
    expect(find.textContaining('already has a link waiting'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
  });
}
