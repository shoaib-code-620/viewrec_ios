import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
    expect(find.text('Tap the mic and talk to me'), findsOneWidget);

    await t.tap(find.bySemanticsLabel('Talk to the assistant'));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('who should I invite first'), findsOneWidget, reason: 'what she heard is shown as your message');
    expect(find.textContaining('customers from the last 30 days'), findsOneWidget, reason: 'she answers');
    expect(voice.said.single, contains('customers from the last 30 days'), reason: 'and says it out loud');
    expect(find.text('Speaking'), findsOneWidget);

    // The speaker button turns her voice off.
    await t.tap(find.byTooltip('Turn her voice off'));
    await t.pump();
    expect(find.byTooltip('Turn her voice on'), findsOneWidget);
    expect(find.text('Speaking'), findsNothing);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
  });
}
