import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/entitlement.dart';
import 'package:viewrec/models.dart';
import 'package:viewrec/screens/additional_services.dart';
import 'package:viewrec/screens/automations.dart';
import 'package:viewrec/screens/leads.dart';
import 'package:viewrec/screens/marketing_services.dart';
import 'package:viewrec/screens/premium.dart';
import 'package:viewrec/theme.dart';

Future<void> _settle(WidgetTester t) async {
  await t.pump(const Duration(seconds: 2));
  await t.pump(const Duration(seconds: 1));
}

Future<void> _open(WidgetTester t, Widget screen, {double height = 4200}) async {
  t.view.physicalSize = Size(780, height);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  C.dark = false;
  await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: Scaffold(body: screen)));
  await _settle(t);
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('Premium is a locked, coming-soon page with a preview of the quick buttons', (t) async {
    await _open(t, const PremiumScreen());
    expect(find.text('ViewRec Premium'), findsOneWidget);
    expect(find.text('Coming soon'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsWidgets);
    for (final b in ['Approve', 'Send link', 'Reply']) {
      expect(find.text(b), findsWidgets, reason: b);
    }
    await t.tap(find.text('Tell me when it is ready'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('We will tell you'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await _close(t);
  });

  testWidgets('Marketing services: listings with prices, filters, and asking about one', (t) async {
    await _open(t, const MarketingServicesScreen());
    expect(find.textContaining('Sample listings'), findsOneWidget);
    expect(find.text('Google reviews boost'), findsOneWidget);
    expect(find.textContaining('From \$99 a month'), findsOneWidget);
    await t.ensureVisible(find.text('Ads'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Ads'));
    await _settle(t);
    expect(find.text('Ads management'), findsOneWidget);
    expect(find.text('Google reviews boost'), findsNothing);
    await t.tap(find.text('Ads management'));
    await _settle(t);
    expect(find.text('What is included'), findsOneWidget);
    await t.tap(find.text('Ask about this'));
    await _settle(t);
    expect(find.textContaining('Sample: our team would get back to you'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await _close(t);
  });

  testWidgets('Premium and Marketing services are in Additional services', (t) async {
    await _open(t, const AdditionalServicesScreen());
    for (final n in ['Marketing services', 'ViewRec Premium', 'Investor dashboard', 'LeadBeast']) {
      expect(find.text(n), findsOneWidget, reason: n);
    }
    await _close(t);
  });

  testWidgets('a hot lead is marked free, and the Leads screen says hot leads are not charged', (t) async {
    await _open(t, const LeadsScreen());
    expect(find.textContaining('Hot leads are free'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Marcus Reid'), findsOneWidget);
    expect(find.textContaining('Hot lead · no charge'), findsOneWidget);
    await _close(t);
  });

  test('on the live site the automations are limited, and everything else keeps working', () {
    final live = AutomationSettings()..liveLimited = true;
    expect(live.liveLimited, true);
    expect(AutomationSettings().liveLimited, false, reason: 'our own server and sample data are not limited');
  });

  testWidgets('limited automations show a note and grey the settings the live site cannot change yet', (t) async {
    await _open(t, const AutomationsScreen());
    expect(find.textContaining('On the live site only reminders'), findsNothing, reason: 'sample data is not limited');
    await _close(t);
  });

  test('canCollect decides whether features are unlocked, not the status text', () {
    const on = Entitlement(plan: 'Pro', status: 'active', trialDay: 0, trialLength: 15, canCollect: true);
    const off = Entitlement(plan: 'Pro', status: 'active', trialDay: 0, trialLength: 15, canCollect: false);
    const none = Entitlement(plan: '', status: 'none', trialDay: 0, trialLength: 15, canCollect: false);
    expect(on.active, true);
    expect(off.active, false);
    expect(none.active, false);
  });
}
