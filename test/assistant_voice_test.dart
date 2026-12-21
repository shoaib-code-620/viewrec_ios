import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viewrec/assistant_brain.dart';
import 'package:viewrec/assistant_voice.dart';
import 'package:viewrec/screens/assistant.dart';
import 'package:viewrec/theme.dart';

/// A voice that "hears" a fixed sentence and records what it is asked to say.
class _FakeVoice implements AssistantVoice {
  final said = <String>[];
  final _speaking = ValueNotifier(false);
  final _listening = ValueNotifier(false);
  @override
  ValueListenable<bool> get speaking => _speaking;
  @override
  ValueListenable<bool> get listening => _listening;
  @override
  Future<bool> speak(String text) async {
    said.add(text);
    _speaking.value = true;
    return true;
  }

  @override
  Future<void> stopSpeaking() async => _speaking.value = false;
  @override
  Future<bool> listen(void Function(String, bool) onText) async {
    _listening.value = true;
    onText('who should I invite', false);
    onText('who should I invite first', true);
    _listening.value = false;
    return true;
  }

  @override
  Future<void> stopListening() async => _listening.value = false;
  @override
  void dispose() {}
}

void main() {
  testWidgets('the assistant hears you, answers, and says the answer out loud', (t) async {
    t.view.physicalSize = const Size(780, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    final voice = _FakeVoice();
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: AssistantScreen(voice: voice)));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Your ViewRec assistant'), findsWidgets);

    await t.tap(find.bySemanticsLabel('Talk to the assistant'));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('who should I invite first'), findsOneWidget, reason: 'what she heard is shown as your message');
    expect(find.textContaining('customers from the last 30 days'), findsWidgets, reason: 'she answers');
    expect(voice.said.single, contains('customers from the last 30 days'), reason: 'and says it out loud');
    expect(find.text('Speaking'), findsWidgets);

    // The speaker button turns her voice off.
    await t.tap(find.byTooltip('Turn her voice off'));
    await t.pump();
    expect(find.byTooltip('Turn her voice on'), findsOneWidget);
    expect(find.text('Speaking'), findsNothing);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('the Talk tab: her face, the mic, and she shows you your numbers', (t) async {
    t.view.physicalSize = const Size(780, 1800);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    C.dark = false;
    final voice = _FakeVoice();
    await t.pumpWidget(MaterialApp(theme: buildTheme(dark: false), home: AssistantScreen(voice: voice)));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Talk'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Tap to talk'), findsOneWidget);
    expect(find.text('How am I doing?'), findsOneWidget);

    await t.tap(find.text('How am I doing?'));
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Testimonials'), findsWidgets, reason: 'the numbers are shown on cards');
    expect(find.text('Videos'), findsWidgets);
    expect(voice.said.single, contains('testimonial'));

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
  });

  test('the assistant works out what to do with what you say', () async {
    Future<AssistantMove> m(String s) => AssistantBrain.decide(s);
    expect((await m('open my gallery')).section, 15);
    expect((await m('Take me to billing')).section, 9);
    expect((await m('show me my reviews')).section, 1);
    expect((await m('go to the phonebook')).section, 3);
    expect((await m('open settings')).section, 10);
    expect((await m('send an invitation')).open, 'invite');
    expect((await m('open the camera')).open, 'record');
    expect((await m('Who should I invite first?')).section, isNull, reason: 'a question is answered, not a command');
    expect((await m('Who should I invite first?')).say, contains('last 30 days'));
    expect((await m('what can you do')).say, contains('never send or delete anything'));
    expect((await m('how am I doing')).facts, isNotEmpty);
    expect((await m('any new leads')).say, isNotEmpty);
    expect((await m('hello')).say, contains('Ava'));
  });
}
