import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// The assistant's voice: it can say things out loud and listen to the person.
/// The chat only talks to this interface, so the phone's own voice can be swapped for a studio voice later (a recorded or cloned voice from a service) without touching the screen.
abstract class AssistantVoice {
  /// True while the assistant is saying something out loud (the avatar's lips follow it).
  ValueListenable<bool> get speaking;

  /// True while the microphone is open.
  ValueListenable<bool> get listening;

  /// Says [text] out loud. Returns false when this phone cannot speak, so the screen can still animate the avatar.
  Future<bool> speak(String text);
  Future<void> stopSpeaking();

  /// Opens the microphone. [onText] gets the words so far, and the last call has `final == true`. Returns false when listening is not possible (no permission, no speech service).
  Future<bool> listen(void Function(String text, bool isFinal) onText);
  Future<void> stopListening();
  void dispose();
}

/// Uses the voices and speech recognition that come with the phone: free, and nothing leaves the device unless the phone's own recogniser sends it.
class DeviceVoice implements AssistantVoice {
  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();
  final ValueNotifier<bool> _speaking = ValueNotifier(false);
  final ValueNotifier<bool> _listening = ValueNotifier(false);
  bool _ttsReady = false;
  bool? _sttReady;

  @override
  ValueListenable<bool> get speaking => _speaking;
  @override
  ValueListenable<bool> get listening => _listening;

  Future<bool> _prepareTts() async {
    if (_ttsReady) return true;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.46);
      await _tts.setPitch(1.08);
      await _tts.setVolume(1);
      await _tts.awaitSpeakCompletion(false);
      _tts.setStartHandler(() => _speaking.value = true);
      _tts.setCompletionHandler(() => _speaking.value = false);
      _tts.setCancelHandler(() => _speaking.value = false);
      _tts.setErrorHandler((_) => _speaking.value = false);
      await _pickWomanVoice();
      _ttsReady = true;
    } catch (_) {
      return false;
    }
    return true;
  }

  /// Prefers an English woman's voice when the phone has one. Otherwise the phone's default is used.
  Future<void> _pickWomanVoice() async {
    try {
      final all = await _tts.getVoices;
      if (all is! List) return;
      Map? best;
      for (final v in all) {
        if (v is! Map) continue;
        final name = '${v['name']}'.toLowerCase();
        final locale = '${v['locale']}'.toLowerCase().replaceAll('_', '-');
        if (!locale.startsWith('en-us')) continue;
        final woman = name.contains('female') || name.contains('-sfg') || name.contains('-iol') || name.contains('samantha') || name.contains('ava') || name.contains('allison');
        if (woman) {
          best = v;
          break;
        }
        best ??= v;
      }
      if (best != null) await _tts.setVoice({'name': '${best['name']}', 'locale': '${best['locale']}'});
    } catch (_) {}
  }

  @override
  Future<bool> speak(String text) async {
    if (!await _prepareTts()) return false;
    try {
      await _tts.stop();
      final r = await _tts.speak(text);
      return r == 1 || r == null;
    } catch (_) {
      _speaking.value = false;
      return false;
    }
  }

  @override
  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
    _speaking.value = false;
  }

  @override
  Future<bool> listen(void Function(String text, bool isFinal) onText) async {
    await stopSpeaking(); // the assistant stops talking to hear the person
    try {
      _sttReady ??= await _stt.initialize(
        onStatus: (s) {
          if (s == 'done' || s == 'notListening') _listening.value = false;
        },
        onError: (_) => _listening.value = false,
      );
      if (_sttReady != true) return false;
      _listening.value = true;
      await _stt.listen(
        onResult: (r) {
          onText(r.recognizedWords, r.finalResult);
          if (r.finalResult) _listening.value = false;
        },
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
        listenOptions: SpeechListenOptions(partialResults: true, cancelOnError: true),
      );
      return true;
    } catch (_) {
      _listening.value = false;
      return false;
    }
  }

  @override
  Future<void> stopListening() async {
    try {
      await _stt.stop();
    } catch (_) {}
    _listening.value = false;
  }

  @override
  void dispose() {
    stopSpeaking();
    stopListening();
    _speaking.dispose();
    _listening.dispose();
  }
}

/// A voice that does nothing: for tests, and for a phone that cannot speak.
class SilentVoice implements AssistantVoice {
  final ValueNotifier<bool> _speaking = ValueNotifier(false);
  final ValueNotifier<bool> _listening = ValueNotifier(false);
  @override
  ValueListenable<bool> get speaking => _speaking;
  @override
  ValueListenable<bool> get listening => _listening;
  @override
  Future<bool> speak(String text) async => false;
  @override
  Future<void> stopSpeaking() async {}
  @override
  Future<bool> listen(void Function(String text, bool isFinal) onText) async => false;
  @override
  Future<void> stopListening() async {}
  @override
  void dispose() {
    _speaking.dispose();
    _listening.dispose();
  }
}
