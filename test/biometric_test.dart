import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/biometric.dart';
import 'package:viewrec/repo.dart';
import 'package:viewrec/screens/settings_extra.dart';
import 'package:viewrec/screens/sign_in.dart';
import 'package:viewrec/theme.dart';

/// A phone with a fingerprint, in memory.
class _FakePhone implements BiometricBackend {
  bool hasFingerprint = true, passes = true;
  String? stored;
  int prompts = 0;
  @override
  Future<bool> available() async => hasFingerprint;
  @override
  Future<bool> confirm(String reason) async {
    prompts++;
    return passes;
  }

  @override
  Future<String?> read() async => stored;
  @override
  Future<void> save(String? value) async => stored = value;
}

void main() {
  settingsTests();
  late _FakePhone phone;
  setUp(() {
    phone = _FakePhone();
    Biometric.backend = phone;
    ApiAuth.persist = null;
    ApiAuth.refreshToken = null;
  });

  test('it is off until the person turns it on, and turning it on needs a fingerprint', () async {
    expect(await Biometric.enabled, false);
    phone.passes = false;
    expect(await Biometric.enable(), false, reason: 'a failed fingerprint does not turn it on');
    expect(await Biometric.enabled, false);
    phone.passes = true;
    expect(await Biometric.enable(), true);
    expect(await Biometric.enabled, true);
  });

  test('it cannot be turned on when the phone has no fingerprint set up', () async {
    phone.hasFingerprint = false;
    expect(await Biometric.available, false);
    expect(await Biometric.enable(), false);
    expect(phone.prompts, 0);
  });

  test('what is saved is the renewable token, never a password, and every new token replaces it', () async {
    ApiAuth.refreshToken = 'refresh-1';
    await Biometric.enable();
    expect(phone.stored, 'refresh-1');
    await ApiAuth.persist!('refresh-2'); // the server issued a new one
    expect(phone.stored, 'refresh-2');
    await ApiAuth.persist!(null); // the server refused it
    expect(await Biometric.enabled, false);
  });

  test('signing in asks for the fingerprint first, and a wrong one signs nobody in', () async {
    await Biometric.enable();
    phone.passes = false;
    expect(await Biometric.signIn(), false);
    phone.passes = true;
    expect(await Biometric.signIn(), true);
  });

  test('with nothing saved there is nothing to sign in with, and no prompt', () async {
    expect(await Biometric.signIn(), false);
    expect(phone.prompts, 0);
  });

  test('turning it off removes the saved token', () async {
    await Biometric.enable();
    await Biometric.disable();
    expect(phone.stored, isNull);
    expect(ApiAuth.persist, isNull);
  });

  test('the new token the server issues while signing in with the fingerprint is saved, so the next fingerprint sign-in works too', () async {
    ApiAuth.refreshToken = 'refresh-1';
    await Biometric.enable();
    ApiAuth.persist = null; // a fresh start of the app: nothing is wired up yet
    final old = Biometric.resume;
    addTearDown(() => Biometric.resume = old);
    Biometric.resume = (token) async {
      expect(token, 'refresh-1');
      await ApiAuth.persist?.call('refresh-2'); // the server replaced it while signing in
      return true;
    };
    expect(await Biometric.signIn(), true);
    expect(phone.stored, 'refresh-2', reason: 'the old token is used up, so the new one must be what is saved');
  });

  testWidgets('the sign-in screen shows the fingerprint button only once it is on', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const SignInScreen()));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('signin_fingerprint')), findsNothing);

    await Biometric.enable();
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const SignInScreen(key: ValueKey('again'))));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('signin_fingerprint')), findsOneWidget);
    expect(find.text('Sign in with fingerprint'), findsOneWidget);
  });
}

void settingsTests() {
  testWidgets('Password & sign-in has a fingerprint switch that turns it on and off', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    final phone = _FakePhone();
    Biometric.backend = phone;
    ApiAuth.refreshToken = 'refresh-1';
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const PasswordSignInScreen()));
    await t.pump(const Duration(seconds: 1));
    final sw = find.byKey(const ValueKey('fingerprint_switch'));
    await t.ensureVisible(sw);
    expect(t.widget<Switch>(sw).value, false);

    await t.tap(sw);
    await t.pump(const Duration(milliseconds: 300));
    expect(phone.stored, 'refresh-1');
    expect(t.widget<Switch>(sw).value, true);

    await t.tap(sw);
    await t.pump(const Duration(milliseconds: 300));
    expect(phone.stored, isNull);
    expect(t.widget<Switch>(sw).value, false);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('without a fingerprint on the phone the switch is not shown', (t) async {
    C.dark = false;
    final phone = _FakePhone()..hasFingerprint = false;
    Biometric.backend = phone;
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: const PasswordSignInScreen()));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('fingerprint_tile')), findsNothing);
  });
}
