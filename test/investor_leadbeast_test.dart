import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/screens/additional_services.dart';
import 'package:viewrec/screens/investor.dart';
import 'package:viewrec/screens/leadbeast.dart';
import 'package:viewrec/theme.dart';
import 'package:viewrec/liquid_widgets.dart';

Future<void> _settle(WidgetTester t) async {
  await t.pump(const Duration(seconds: 2));
  await t.pump(const Duration(seconds: 1));
}

Future<void> _open(WidgetTester t, Widget screen) async {
  t.view.physicalSize = const Size(780, 4000);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  C.dark = false;
  await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: Scaffold(body: screen)));
  await _settle(t);
}

/// The tab chips scroll sideways, so bring one into view before tapping it.
Future<void> _tab(WidgetTester t, String name) async {
  await t.ensureVisible(find.text(name).first);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(find.text(name).first);
  await _settle(t);
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('investor dashboard: five tabs, one investor, and the numbers add up', (t) async {
    await _open(t, const InvestorScreen());
    expect(find.textContaining('Sample data'), findsOneWidget);
    expect(find.text('Alex Morgan'), findsOneWidget);
    for (final tab in ['Overview', 'Payments', 'Benefits', 'Data room', 'Deal terms']) {
      expect(find.text(tab), findsOneWidget, reason: tab);
    }
    // Overview
    expect(find.text('\$50,000'), findsOneWidget);
    expect(find.text('\$3,333.36'), findsOneWidget, reason: 'eight payments of 416.67');
    expect(find.text('Deal timeline'), findsOneWidget);
    expect(find.text('Upcoming dues'), findsOneWidget);
    // Payments
    await _tab(t, 'Payments');
    expect(find.text('Export CSV'), findsOneWidget);
    await t.tap(find.text('Paid').first);
    await _settle(t);
    expect(find.text('Upcoming'), findsNothing, reason: 'only paid payments are listed');
    // Benefits
    await _tab(t, 'Benefits');
    expect(find.text('Free Pro Plus plan'), findsOneWidget);
    expect(find.textContaining('500'), findsOneWidget);
    // Data room: the upload button is off, with the reason
    await _tab(t, 'Data room');
    expect(find.text('Signed promissory note'), findsOneWidget);
    expect(find.textContaining('Uploads are switched off'), findsOneWidget);
    // Deal terms: the three rate tiers, and the legal wording is a clear placeholder
    await _tab(t, 'Deal terms');
    expect(find.text('10%'), findsOneWidget);
    expect(find.text('12%'), findsOneWidget);
    expect(find.text('15%'), findsOneWidget);
    expect(find.textContaining('goes here, word for word'), findsOneWidget);
    await _close(t);
  });

  testWidgets('investor dashboard: Admin preview switches between deals; an investor sees only their own', (t) async {
    await _open(t, const InvestorScreen());
    expect(find.text('Priya Shah'), findsNothing, reason: 'an investor never sees other deals');
    await t.tap(find.byType(LiquidSwitch).first);
    await _settle(t);
    expect(find.text('Priya Shah'), findsOneWidget);
    await t.tap(find.text('Priya Shah'));
    await _settle(t);
    expect(find.text('\$120,000'), findsOneWidget);
    await _close(t);
  });

  testWidgets('LeadBeast: every tab opens, replies need approval, and deals move along', (t) async {
    await _open(t, const LeadBeastScreen());
    expect(find.textContaining('Nothing is searched, sent or called'), findsOneWidget);
    // Overview
    expect(find.text('Funnel'), findsOneWidget);
    expect(find.text('Cost guard'), findsOneWidget);
    expect(find.text('Needs attention'), findsOneWidget);
    // Ideal customer
    await _tab(t, 'Ideal customer');
    expect(find.text('Launch Lab'), findsOneWidget);
    await t.tap(find.text('Test this offer'));
    await _settle(t);
    expect(find.textContaining('Tested on 40 leads'), findsOneWidget);
    // Leads: scored, with channels locked until consent
    await _tab(t, 'Leads');
    expect(find.text('Northside Roofing'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsWidgets);
    // Outreach
    await _tab(t, 'Outreach');
    expect(find.text('Roofers North'), findsOneWidget);
    expect(find.text('A/B test'), findsWidgets);
    // Inbox: a draft is never sent until approved
    await _tab(t, 'Inbox');
    expect(find.text('AI draft'), findsWidgets);
    expect(find.textContaining('Approved (sample'), findsNothing);
    await t.tap(find.text('Approve and send').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Approved (sample, nothing sent)'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    // Deals: tap a deal to move it on
    await _tab(t, 'Deals');
    expect(find.text('Contacted'), findsWidgets);
    final before = find.text('Move to Meeting').evaluate().length;
    await t.tap(find.text('Move to Meeting').first);
    await _settle(t);
    expect(find.text('Move to Meeting').evaluate().length, isNot(before));
    // Market and Settings
    await _tab(t, 'Market');
    expect(find.textContaining('Solved by'), findsWidgets);
    await _tab(t, 'Settings');
    expect(find.text('Connectors'), findsOneWidget);
    expect(find.text('Policy'), findsOneWidget);
    expect(find.text('Approve every AI reply before it is sent'), findsOneWidget);
    await _close(t);
  });

  testWidgets('both are inside Additional services, and each opens', (t) async {
    await _open(t, const AdditionalServicesScreen());
    expect(find.text('Investor dashboard'), findsOneWidget);
    expect(find.text('LeadBeast'), findsOneWidget);
    await t.ensureVisible(find.text('Investor dashboard'));
    await t.tap(find.text('Investor dashboard'));
    await _settle(t);
    expect(find.textContaining('Sample data'), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await _settle(t);
    await t.ensureVisible(find.text('LeadBeast'));
    await t.tap(find.text('LeadBeast'));
    await _settle(t);
    expect(find.textContaining('Nothing is searched, sent or called'), findsOneWidget);
    await _close(t);
  });
}
