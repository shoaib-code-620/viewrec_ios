import 'package:flutter/material.dart';
import '../assistant_brain.dart';
import '../assistant_voice.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets.dart';
import 'human_avatar.dart';
import 'invite_composer.dart';
import 'record.dart';

class _Msg {
  final String text;
  final bool mine;
  const _Msg(this.text, this.mine);
}

/// Ava, the assistant. Two ways to use her: Type, a chat, and Talk, where her face fills the screen, she listens to you, answers out loud,
/// shows you your numbers and takes you where you ask.
class AssistantScreen extends StatefulWidget {
  /// The voice to use. Tests give a silent one; the app uses the phone's own voice, which is made only when it is first needed.
  final AssistantVoice? voice;

  /// The app's main screen, so she can take you to a section. Found by herself when not given.
  final ShellState? shell;

  /// Start on the Talk tab.
  final bool talk;
  const AssistantScreen({super.key, this.voice, this.shell, this.talk = false});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final msgs = <_Msg>[
    const _Msg('Hello. I am Ava, the ViewRec assistant. Ask me how you are doing, who to invite, or tell me where to take you.', false),
  ];

  late bool _talkTab = widget.talk;
  bool typing = false;

  /// What the person just said, shown on the Talk tab while and after she hears it.
  String _heard = '';

  /// Her latest answer, and what she is showing with it (numbers, people, a destination).
  String _caption = '';
  AssistantMove? _move;

  /// Lips move while she talks (out loud, or on a timer when the phone cannot speak).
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

  static const typeSuggestions = ['Who should I invite first?', 'How am I doing?', 'Open my gallery', 'Any new leads?'];
  static const talkSuggestions = ['How am I doing?', 'Open my gallery', 'Any new leads?', 'Send an invitation'];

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

  /// Handles one thing the person said or typed: she works out what to do, says it, shows it and does it.
  Future<void> _send([String? text]) async {
    final t = (text ?? input.text).trim();
    if (t.isEmpty) return;
    input.clear();
    final id = ++_speakId;
    _voice?.stopSpeaking();
    setState(() {
      msgs.add(_Msg(t, true));
      typing = true;
      _heard = t;
      _caption = '';
      _move = null;
      _timerSpeaking = false;
    });
    _toEnd();
    // She takes a moment, like a person would, while she looks it up.
    final results = await Future.wait<Object?>([AssistantBrain.decide(t), Future<void>.delayed(const Duration(milliseconds: 800))]);
    final move = results.first as AssistantMove;
    if (!mounted || id != _speakId) return;
    setState(() {
      msgs.add(_Msg(move.say, false));
      typing = false;
      _caption = move.say;
      _move = move;
    });
    _toEnd();
    if (voiceOn) {
      final said = await voice.speak(move.say);
      if (!said && mounted && id == _speakId) {
        // This phone cannot speak: the lips still move for about as long as the answer takes to read.
        setState(() => _timerSpeaking = true);
        await Future.delayed(Duration(milliseconds: (move.say.length * 45).clamp(1200, 6000)));
        if (mounted && id == _speakId) setState(() => _timerSpeaking = false);
      }
    }
    await _perform(move, id);
  }

  /// Does what she said she would: takes you to a section, or opens a tool. She waits until she has finished speaking.
  Future<void> _perform(AssistantMove move, int id) async {
    if (move.section == null && move.open == null) return;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final end = DateTime.now().add(const Duration(milliseconds: 3500));
    while (mounted && id == _speakId && speaking && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    if (!mounted || id != _speakId) return;
    final shell = widget.shell ?? ShellState.current;
    if (move.section != null) {
      if (shell == null) {
        showMsg(context, 'Open it from the menu: I cannot reach it from here.');
        return;
      }
      shell.goTo(move.section!);
      Navigator.of(context).pop(); // she steps aside so you see where she took you
      return;
    }
    switch (move.open) {
      case 'invite':
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const InviteComposerScreen()));
      case 'record':
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RecordScreen()));
      case 'link':
        showVideoLinkSheet(context);
    }
  }

  /// Taps on the microphone: she listens, the words appear as they are heard, and when the person stops she answers.
  Future<void> _mic() async {
    if (_micBusy) return;
    if (listening) {
      await voice.stopListening();
      return;
    }
    _micBusy = true;
    _speakId++;
    setState(() {
      _timerSpeaking = false;
      _heard = '';
    });
    final ok = await voice.listen((words, isFinal) {
      if (!mounted) return;
      input.text = words;
      setState(() => _heard = words);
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

  void _setTab(bool talk) {
    if (talk == _talkTab) return;
    _voice?.stopListening();
    setState(() => _talkTab = talk);
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.animateTo(scroll.position.maxScrollExtent + 80, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  @override
  void dispose() {
    _speakId++;
    _voice?.speaking.removeListener(_voiceChanged);
    _voice?.listening.removeListener(_voiceChanged);
    _voice?.dispose();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  String get _status => typing
      ? 'Thinking…'
      : listening
          ? 'Listening… tell me'
          : (speaking ? 'Speaking' : 'Your ViewRec assistant');

  // ------------------------------------------------------------------ pieces

  Widget _tabs() => Container(
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(999), border: Border.all(color: C.border)),
        child: Row(children: [
          for (final t in const [(false, 'Type', Icons.keyboard_alt_outlined), (true, 'Talk', Icons.graphic_eq_rounded)])
            Expanded(
              child: Semantics(
                button: true,
                selected: _talkTab == t.$1,
                label: t.$2,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setTab(t.$1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: _talkTab == t.$1 ? C.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(t.$3, size: 18, color: _talkTab == t.$1 ? Colors.white : C.muted),
                      const SizedBox(width: 6),
                      Text(t.$2, style: TextStyle(fontWeight: FontWeight.w800, color: _talkTab == t.$1 ? Colors.white : C.muted)),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      );

  /// The things she is showing: numbers, people, and where she is taking you.
  Widget _cards(AssistantMove m) {
    if (m.facts.isEmpty && m.people.isEmpty && m.where == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (m.facts.isNotEmpty)
        Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
          for (final f in m.facts)
            Container(
              width: 104,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.border)),
              child: Column(children: [
                Text(f.$2, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: C.primary)),
                const SizedBox(height: 2),
                Muted(f.$1, size: 12, align: TextAlign.center),
              ]),
            ),
        ]),
      if (m.people.isNotEmpty)
        for (final p in m.people)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.border)),
            child: Row(children: [
              Icon(Icons.person_rounded, color: C.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(p.$1, style: const TextStyle(fontWeight: FontWeight.w700))),
              if (p.$2.isNotEmpty) Flexible(child: Muted(p.$2, size: 12.5)),
            ]),
          ),
      if (m.where != null)
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: C.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.primary.withValues(alpha: 0.35))),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.near_me_rounded, color: C.primary, size: 18),
            const SizedBox(width: 8),
            Flexible(child: Text('Taking you to ${m.where}', style: TextStyle(fontWeight: FontWeight.w800, color: C.primary))),
          ]),
        ),
    ]);
  }

  Widget _typeTab() => Column(children: [
        if (MediaQuery.of(context).viewInsets.bottom == 0)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              HumanAvatar(size: 96, talking: speaking, thinking: typing, listening: listening),
              const SizedBox(height: 6),
              const Text('Ava', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              Muted(_status, size: 12.5),
            ]),
          ),
        Expanded(
          child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), children: [
            for (final m in msgs)
              Align(
                alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (!m.mine) const Padding(padding: EdgeInsets.only(right: 8, bottom: 10), child: HumanAvatar(size: 30, animate: false)),
                    Flexible(
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: m.mine ? C.primary : C.surface,
                          border: m.mine ? null : Border.all(color: C.border),
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(18),
                            topRight: const Radius.circular(18),
                            bottomLeft: Radius.circular(m.mine ? 18 : 4),
                            bottomRight: Radius.circular(m.mine ? 4 : 18),
                          ),
                        ),
                        child: Text(m.text, style: const TextStyle(height: 1.4, fontSize: 15)),
                      ),
                    ),
                  ],
                ),
              ),
            if (_move != null && !typing) Padding(padding: const EdgeInsets.only(left: 38, bottom: 10), child: _cards(_move!)),
            if (typing) const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.all(8), child: Muted('Thinking…', size: 13))),
            if (msgs.length == 1)
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in typeSuggestions)
                  ActionChip(label: Text(s, style: const TextStyle(fontSize: 13)), backgroundColor: C.surface, side: BorderSide(color: C.border), onPressed: () => _send(s)),
              ]),
          ]),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: BoxDecoration(color: C.surface, border: Border(top: BorderSide(color: C.border))),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: input,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: 'Ask me anything',
                  hintStyle: TextStyle(color: C.muted),
                  filled: true,
                  fillColor: C.bg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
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
                  child: SizedBox(width: 46, height: 46, child: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, size: 22, color: listening ? Colors.white : C.primary)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: C.primary,
              shape: const CircleBorder(),
              child: InkWell(customBorder: const CircleBorder(), onTap: _send, child: const SizedBox(width: 46, height: 46, child: Icon(Icons.arrow_upward_rounded, size: 20))),
            ),
          ]),
        ),
      ]);

  /// Her face, large, with a glow that shows what she is doing: blue while she talks, red while she listens.
  Widget _talkBody() {
    final glow = listening ? C.rec : (speaking ? C.primary : (typing ? C.amber : C.border));
    final live = listening || speaking || typing;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
      Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: glow.withValues(alpha: live ? 0.9 : 0.5), width: 3),
            boxShadow: live ? [BoxShadow(color: glow.withValues(alpha: 0.35), blurRadius: 36, spreadRadius: 4)] : null,
          ),
          child: HumanAvatar(size: 230, talking: speaking, thinking: typing, listening: listening),
        ),
      ),
      const SizedBox(height: 12),
      const Center(child: Text('Ava', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22))),
      Center(child: Muted(_status, size: 13.5)),
      if (_heard.isNotEmpty) ...[
        const SizedBox(height: 14),
        Center(child: Text('"$_heard"', textAlign: TextAlign.center, style: TextStyle(fontStyle: FontStyle.italic, color: C.muted, fontSize: 15))),
      ],
      if (_caption.isNotEmpty && !typing) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: C.border)),
          child: Text(_caption, textAlign: TextAlign.center, style: const TextStyle(height: 1.4, fontSize: 15.5)),
        ),
      ],
      if (_move != null && !typing) ...[const SizedBox(height: 12), _cards(_move!)],
      if (_move == null && !typing && !listening) ...[
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
          for (final s in talkSuggestions) ActionChip(label: Text(s, style: const TextStyle(fontSize: 13)), backgroundColor: C.surface, side: BorderSide(color: C.border), onPressed: () => _send(s)),
        ]),
      ],
    ]);
  }

  Widget _micOrb() => Padding(
        padding: const EdgeInsets.only(bottom: 18, top: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Semantics(
            button: true,
            label: listening ? 'Stop listening' : 'Tap to talk',
            child: GestureDetector(
              onTap: _mic,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: listening ? const [Color(0xFFFF7A7A), Color(0xFFE5484D)] : C.gradBlue),
                  boxShadow: [BoxShadow(color: (listening ? C.rec : C.primary).withValues(alpha: 0.4), blurRadius: listening ? 30 : 18, spreadRadius: listening ? 4 : 0, offset: const Offset(0, 6))],
                ),
                child: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 36),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Muted(listening ? 'Tap to stop' : 'Tap to talk', size: 13),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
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
            _tabs(),
            Expanded(child: _talkTab ? _talkBody() : _typeTab()),
            if (_talkTab) _micOrb(),
          ]),
        ),
      );
}
