import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/entitlement.dart';
import 'package:viewrec/media_data.dart';
import 'package:viewrec/models.dart';
import 'package:viewrec/screens/automations.dart';
import 'package:viewrec/shell.dart';
import 'package:viewrec/theme.dart';
import 'package:viewrec/liquid_widgets.dart';

Future<void> _settle(WidgetTester t) async {
  await t.pump(const Duration(seconds: 2));
  await t.pump(const Duration(seconds: 1));
}

void main() {
  test('the email, text and WhatsApp links keep spaces as %20, never "+"', () {
    final msg = videoLinkMessage('https://viewrec.com/r/demo');
    for (final channel in ['email', 'sms', 'whatsapp']) {
      final raw = shareUri(channel, msg).toString();
      expect(raw.contains('+'), false, reason: '$channel must not turn spaces into plus signs');
      expect(raw.contains('%20'), true);
    }
    final mail = shareUri('email', msg);
    expect(mail.scheme, 'mailto');
    expect(mail.toString(), contains('subject=A%20quick%20favour'));
    // What the email app reads back is the original words.
    expect(Uri.decodeComponent(mail.toString().split('body=').last), msg);
    expect(shareUri('sms', msg).scheme, 'sms');
    expect(shareUri('whatsapp', msg).host, 'wa.me');
  });

  test('the trial shows as hours, minutes and seconds, never days', () {
    expect(formatTrialLeft(const Duration(hours: 48, minutes: 24, seconds: 10)), '48 h 24 m 10 s');
    expect(formatTrialLeft(const Duration(days: 11, hours: 6)), '270 h 0 m 0 s');
    expect(formatTrialLeft(const Duration(seconds: 59)), '0 h 0 m 59 s');
    expect(formatTrialLeft(const Duration(seconds: -5)), '0 h 0 m 0 s');
  });

  testWidgets('the countdown ticks every second', (t) async {
    var clock = DateTime(2026, 12, 1, 10);
    TrialCountdown.now = () => clock;
    addTearDown(() => TrialCountdown.now = DateTime.now);
    final end = clock.add(const Duration(hours: 2, minutes: 0, seconds: 30));
    await t.pumpWidget(MaterialApp(home: Scaffold(body: TrialCountdown(end: end, builder: (c, left) => Text(formatTrialLeft(left))))));
    final first = (t.widget(find.byType(Text)) as Text).data;
    await t.pump(const Duration(seconds: 1));
    clock = clock.add(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    final later = (t.widget(find.byType(Text)) as Text).data;
    expect(later, isNot(first), reason: 'the seconds move');
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('billing carries the exact trial end time', () {
    final b = BillingInfo.fromJson({'plan': 'Pro', 'status': 'trial', 'trialDay': 3, 'trialLength': 15, 'trialEndsAt': '2026-12-16T10:00:00.000Z'});
    expect(b.trialEndsAt, DateTime.utc(2026, 12, 16, 10));
    expect(BillingInfo.fromJson({'plan': 'Pro', 'status': 'trial'}).trialEndsAt, isNull);
  });

  test('automation settings round-trip with the new options and keep defaults for an older server', () {
    final old = AutomationSettings.fromJson({'requestAfterJob': true, 'channel': 'sms'});
    expect(old.followUpHours, 24);
    expect(old.lowRatingMax, 3);
    expect(old.leadAutoReply, true);
    final j = AutomationSettings(sendAfterHours: 5, lowRatingMax: 2).toJson();
    expect(j['sendAfterHours'], 5);
    expect(j['lowRatingMax'], 2);
    expect(j.containsKey('leadReplyText'), true);
  });

  testWidgets('the automations screen has the new options and an activity log', (t) async {
    t.view.physicalSize = const Size(780, 7000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const Scaffold(body: AutomationsScreen())));
    await _settle(t);
    for (final text in ['Smart timing', 'Follow-ups', 'Protect your reputation', 'New requests', 'Your week', 'Recent activity']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Keep low ratings private'), findsOneWidget);
    expect(find.text('Reply to new requests straight away'), findsOneWidget);
    expect(find.textContaining('Invitation sent to Priya Nair'), findsOneWidget, reason: 'the activity log lists what happened');
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('saving the automations reloads Home, so the "Set your reminders" step can tick', (t) async {
    t.view.physicalSize = const Size(780, 7000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const Scaffold(body: AutomationsScreen())));
    await _settle(t);
    final before = mediaRevision.value;
    await t.tap(find.byType(LiquidSwitch).first);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Save automations'));
    await _settle(t);
    expect(mediaRevision.value, greaterThan(before));
    await t.pump(const Duration(seconds: 6));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
  });
}
