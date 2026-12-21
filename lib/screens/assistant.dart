import 'package:flutter/material.dart';

import '../assistant_voice.dart';
import '../theme.dart';
import '../widgets.dart';
import 'human_avatar.dart';

class _Msg {
  final String text;
  final bool mine;
  const _Msg(this.text, this.mine);
}

/// "Ask me anything" assistant chat.
class AssistantScreen extends StatefulWidget {
  /// The voice to use. Tests give a silent one; the app uses the phone's own voice, which is made only when it is first needed.
  final AssistantVoice? voice;
  const AssistantScreen({super.key, this.voice});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final msgs = <_Msg>[
    const _Msg(
      "Hello. I am the ViewRec assistant. Ask me how to get more videos, who to invite, or how to post a testimonial.",
      false,
    ),
  ];
  bool typing = false;

  /// Lips move while the assistant talks (out loud, or on a timer when the phone cannot speak).
  bool _timerSpeaking = false;
  int _speakId = 0;

  /// Whether answers are read out loud. The speaker button turns it off.
  bool voiceOn = true;
  bool _micBusy = false;
  AssistantVoice? _voice;
  AssistantVoice get voice {
    if (_voice == null) {
      _voice = DeviceVoice();
      _attach(_voice!);
    }
    return _voice!;
  }

  bool get speaking => _timerSpeaking || (_voice?.speaking.value ?? false);
  bool get listening => _voice?.listening.value ?? false;

  static const suggestions = [
    'Who should I invite first?',
    'How do I post to Facebook?',
    'Write a thank-you reply',
    'What does Pro include?',
  ];

  String _answer(String q) {
    final s = q.toLowerCase();
    if (s.contains('invite'))
      return 'Start with customers from the last 30 days who replied to you or left a 5-star review. They are the most likely to record. You will see them marked "Suggested" in your Phonebook.';
    if (s.contains('facebook') || s.contains('post'))
      return 'Open Connected accounts, connect Facebook, then go to Create content, pick a testimonial and choose Facebook. Nothing is posted until you press Schedule.';
    if (s.contains('thank'))
      return 'Try: "Thank you so much for taking the time to record that - it means a lot to the whole team. See you next time!"';
    if (s.contains('pro'))
      return 'Pro adds your logo on invitations, up to 5 reminders, Facebook and Instagram posting with no monthly limit, embeds and a testimonial wall, subtitles, and avatar mode for camera-shy customers.';
    return 'Good question. I can help with invitations, publishing and your plan. Try asking "Who should I invite first?"';
  }

  Future<void> _send([String? text]) async {
    final t = (text ?? input.text).trim();
    if (t.isEmpty) return;
    input.clear();
    setState(() {
      msgs.add(_Msg(t, true));
      typing = true;
    });
    _toEnd();
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final reply = _answer(t);
    final id = ++_speakId;
    setState(() {
      msgs.add(_Msg(reply, false));
      typing = false;
    });
    _toEnd();
    if (!voiceOn) return;
    final said = await voice.speak(reply);
    if (!said && mounted && id == _speakId) {
      // This phone cannot speak: the lips still move for about as long as the answer takes to read.
      setState(() => _timerSpeaking = true);
      await Future.delayed(Duration(milliseconds: (reply.length * 45).clamp(1200, 6000)));
      if (mounted && id == _speakId) setState(() => _timerSpeaking = false);
    }
  }

  /// Taps on the microphone: she listens, the words appear in the box as they are heard, and when the person stops she answers.
  Future<void> _mic() async {
    if (_micBusy) return;
    if (listening) {
      await voice.stopListening();
      return;
    }
    _micBusy = true;
    _speakId++;
    setState(() => _timerSpeaking = false);
    final ok = await voice.listen((words, isFinal) {
      if (!mounted) return;
      input.text = words;
      if (isFinal && words.trim().isNotEmpty) _send();
    });
    _micBusy = false;
    if (!ok && mounted) showMsg(context, "I can't hear you right now. Allow the microphone for ViewRec in your phone's settings and try again.");
  }

  void _toggleVoice() {
    setState(() => voiceOn = !voiceOn);
    if (!voiceOn) {
      _speakId++;
      _timerSpeaking = false;
      _voice?.stopSpeaking();
    }
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (scroll.hasClients)
      scroll.animateTo(
        scroll.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
  });

  @override
  void initState() {
    super.initState();
    // Rebuild when the voice starts or stops, so the lips and the status line follow it.
    if (widget.voice != null) {
      _voice = widget.voice;
      _attach(_voice!);
    }
  }

  void _attach(AssistantVoice v) {
    v.speaking.addListener(_voiceChanged);
    v.listening.addListener(_voiceChanged);
  }

  void _voiceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _voice?.speaking.removeListener(_voiceChanged);
    _voice?.listening.removeListener(_voiceChanged);
    _voice?.dispose();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(children: [
              const Expanded(child: BackHeader('Ask me anything')),
              IconButton(
                tooltip: voiceOn ? 'Turn her voice off' : 'Turn her voice on',
                onPressed: _toggleVoice,
                icon: Icon(voiceOn ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: voiceOn ? C.primary : C.muted),
              ),
            ]),
          ),
          // The assistant's face. It is hidden while the keyboard is up, so the chat keeps its room.
          if (MediaQuery.of(context).viewInsets.bottom == 0)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  HumanAvatar(size: 112, talking: speaking, thinking: typing, listening: listening),
                  const SizedBox(height: 6),
                  const Text(
                    'Ava',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                  ),
                  Muted(
                    typing
                        ? 'Thinking…'
                        : listening
                            ? 'Listening… tell me'
                            : (speaking ? 'Speaking' : 'Tap the mic and talk to me'),
                    size: 12.5,
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              children: [
                for (final m in msgs)
                  Align(
                    alignment: m.mine
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (!m.mine)
                          const Padding(
                            padding: EdgeInsets.only(right: 8, bottom: 10),
                            child: HumanAvatar(size: 30, animate: false),
                          ),
                        Flexible(
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.72,
                            ),
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: m.mine ? C.primary : C.surface,
                              border: m.mine
                                  ? null
                                  : Border.all(color: C.border),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(18),
                                topRight: const Radius.circular(18),
                                bottomLeft: Radius.circular(m.mine ? 18 : 4),
                                bottomRight: Radius.circular(m.mine ? 4 : 18),
                              ),
                            ),
                            child: Text(
                              m.text,
                              style: const TextStyle(height: 1.4, fontSize: 15),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (typing)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: Muted('Thinking…', size: 13),
                    ),
                  ),
                if (msgs.length == 1)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in suggestions)
                        ActionChip(
                          label: Text(s, style: const TextStyle(fontSize: 13)),
                          backgroundColor: C.surface,
                          side: BorderSide(color: C.border),
                          onPressed: () => _send(s),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              color: C.surface,
              border: Border(top: BorderSide(color: C.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: 'Ask me anything',
                      hintStyle: TextStyle(color: C.muted),
                      filled: true,
                      fillColor: C.bg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: listening ? 'Stop listening' : 'Talk to the assistant',
                  child: Material(
                    color: listening ? C.rec : C.surface2,
                    shape: CircleBorder(side: BorderSide(color: listening ? C.rec : C.border)),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _mic,
                      child: SizedBox(
                        width: 46,
                        height: 46,
                        child: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, size: 22, color: listening ? Colors.white : C.primary),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: C.primary,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _send,
                    child: const SizedBox(
                      width: 46,
                      height: 46,
                      child: Icon(Icons.arrow_upward_rounded, size: 20),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
