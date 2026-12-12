import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../app/app.dart';
import '../../core/api.dart';
import '../../core/models.dart';
import '../../shared/widgets/common.dart';

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key, this.initialPlant});
  final String? initialPlant;
  @override
  ConsumerState<AssistantScreen> createState() => _AssistantState();
}

class _AssistantState extends ConsumerState<AssistantScreen> {
  final input = TextEditingController();
  final recorder = AudioRecorder();
  final audio = AudioPlayer();
  final turns = <ChatTurn>[];
  List<Plant> plants = [];
  List<Json> languages = [];
  String? session, plant, error, recordPath;
  String lang = 'en';
  bool busy = false, recording = false, spoken = false;
  @override
  void initState() {
    super.initState();
    plant = widget.initialPlant;
    ref
        .read(apiProvider)
        .plants()
        .then((x) {
          if (mounted) setState(() => plants = x);
        })
        .catchError((_) {});
    ref
        .read(apiProvider)
        .languages()
        .then((x) {
          if (mounted) setState(() => languages = x);
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    input.dispose();
    recorder.dispose();
    audio.dispose();
    super.dispose();
  }

  Future<void> openSessions() async {
    try {
      final p = await ref.read(apiProvider).page('/chat/sessions');
      final items = (p['content'] as List? ?? const [])
          .whereType<Map>()
          .map((x) => Map<String, dynamic>.from(x))
          .toList();
      if (!mounted) return;
      final chosen = await showModalBottomSheet<Json>(
        context: context,
        builder: (c) => SafeArea(
          child: ListView(
            children: [
              const ListTile(title: Text('Recent conversations')),
              if (items.isEmpty)
                const ListTile(title: Text('No saved conversations yet.')),
              for (final x in items)
                ListTile(
                  title: Text((x['plant_id'] as String?) ?? 'Plant knowledge'),
                  subtitle: Text(
                    '${x['language'] ?? 'en'}  -  ${x['updated_at'] ?? ''}',
                  ),
                  onTap: () => Navigator.pop(c, x),
                ),
            ],
          ),
        ),
      );
      if (chosen == null) return;
      final id = chosen['session_id'] as String;
      final m = await ref
          .read(apiProvider)
          .page('/chat/sessions/$id/messages', size: 100);
      final rows = (m['content'] as List? ?? const []).whereType<Map>().map(
        (x) => Map<String, dynamic>.from(x),
      );
      setState(() {
        session = id;
        plant = chosen['plant_id'] as String?;
        lang = chosen['language'] as String? ?? lang;
        turns
          ..clear()
          ..addAll(
            rows.map(
              (x) => ChatTurn(
                role: (x['role'] as String? ?? 'assistant').toLowerCase(),
                content: x['content'] as String? ?? '',
                createdAt: x['created_at'] as String?,
                sources: ((x['sources'] as List?) ?? const [])
                    .whereType<Map>()
                    .map(
                      (y) => SourceRef.fromJson(Map<String, dynamic>.from(y)),
                    )
                    .toList(),
                audioUrl: (x['voice_output'] as Map?)?['audio_url'] as String?,
              ),
            ),
          );
      });
    } catch (e) {
      setState(() => error = 'Conversation history could not be loaded. $e');
    }
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty || busy) return;
    input.clear();
    setState(() => busy = true);
    try {
      final j = await ref
          .read(apiProvider)
          .sendChat(
            session: session,
            plant: plant,
            message: text,
            language: lang,
            audio: spoken,
          );
      session = j['session_id'] as String?;
      final sources = ((j['sources'] as List?) ?? const [])
          .whereType<Map>()
          .map((x) => SourceRef.fromJson(Map<String, dynamic>.from(x)))
          .toList();
      final createdAt = DateTime.now().toIso8601String();
      turns.add(ChatTurn(role: 'user', content: text, createdAt: createdAt));
      turns.add(
        ChatTurn(
          role: 'assistant',
          content: j['answer'] as String? ?? '',
          sources: sources,
          audioUrl: (j['voice_output'] as Map?)?['audio_url'] as String?,
          createdAt: createdAt,
        ),
      );
    } catch (e) {
      input.text = text;
      error = apiErrorMessage(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> startVoice() async {
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      setState(
        () => error =
            'Microphone permission is required to send a voice question.',
      );
      return;
    }
    final file =
        '${Directory.systemTemp.path}/dravya-${DateTime.now().millisecondsSinceEpoch}.m4a';
    try {
      await recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: file,
      );
      setState(() => recording = true);
    } catch (e) {
      setState(() => error = 'Recording could not start. $e');
    }
  }

  Future<void> stopVoice() async {
    final path = await recorder.stop();
    setState(() => recording = false);
    if (path == null) return;
    if (await File(path).length() > 10 * 1024 * 1024) {
      setState(
        () => error = 'The recording exceeds the 10 MiB upload limit. Please record a shorter question.',
      );
      return;
    }
    setState(() => busy = true);
    try {
      final j = await ref
          .read(apiProvider)
          .voice(File(path), session: session, plant: plant, language: lang);
      session = j['session_id'] as String?;
      turns.add(
        ChatTurn(
          role: 'user',
          content: j['transcript'] as String? ?? 'Voice question',
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
      turns.add(
        ChatTurn(
          role: 'assistant',
          content: j['answer'] as String? ?? '',
          sources: ((j['sources'] as List?) ?? const [])
              .whereType<Map>()
              .map((x) => SourceRef.fromJson(Map<String, dynamic>.from(x)))
              .toList(),
          audioUrl: (j['voice_output'] as Map?)?['audio_url'] as String?,
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
    } catch (e) {
      error = apiErrorMessage(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fallbackLanguages = const [
      {'code': 'en', 'name': 'English'},
      {'code': 'hi', 'name': 'Hindi'},
      {'code': 'kn', 'name': 'Kannada'},
      {'code': 'ta', 'name': 'Tamil'},
    ];
    final availableLanguages = languages.isEmpty
        ? fallbackLanguages
        : languages;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SOURCE-GROUNDED CONVERSATION',
                style: TextStyle(
                  color: sage,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.25,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Knowledge assistant',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 25,
                        color: ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Recent conversations',
                    onPressed: openSessions,
                    icon: const Icon(Icons.history),
                  ),
                  IconButton(
                    tooltip: 'New conversation',
                    onPressed: () => setState(() {
                      session = null;
                      turns.clear();
                      error = null;
                    }),
                    icon: const Icon(Icons.add_comment_outlined),
                  ),
                  IconButton(
                    tooltip: 'Profile',
                    onPressed: () => context.push('/profile'),
                    icon: const Icon(Icons.account_circle_outlined),
                  ),
                ],
              ),
              const Text(
                'Ask a botanical question and review returned sources.',
                style: TextStyle(color: muted, fontSize: 12, height: 1.4),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String?>(
                  initialValue: plant,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Plant context',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text(
                        'All plants',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ...plants.map(
                      (p) => DropdownMenuItem<String?>(
                        value: p.id,
                        child: Text(
                          p.commonName.isEmpty ? p.identifier : p.commonName,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    plant = v;
                    session = null;
                    turns.clear();
                  }),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  initialValue: lang,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Reply in',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                  items: availableLanguages
                      .map(
                        (language) => DropdownMenuItem<String>(
                          value: language['code'] as String,
                          child: Text(
                            language['name'] as String,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => lang = v ?? 'en'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(14, 2, 14, 10),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: line),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x100f2b1b),
                  blurRadius: 12,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (error != null) ...[
                        messageBox(error!),
                        const SizedBox(height: 8),
                      ],
                      if (turns.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: const Color(0xfff1f5ef),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.spa_outlined, color: forest),
                              const SizedBox(height: 10),
                              const Text(
                                'A GROUNDED PLACE TO ASK',
                                style: TextStyle(
                                  color: sage,
                                  fontSize: 10,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Where would you like to begin?',
                                style: TextStyle(
                                  fontFamily: 'Georgia',
                                  fontSize: 21,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Ask about a plant or explore medicinal plant knowledge. Sources appear with the reply when available.',
                                style: TextStyle(
                                  color: muted,
                                  height: 1.5,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 14),
                              for (final suggestion in const [
                                'What can you tell me about Tulasi?',
                                'How can I identify a medicinal plant?',
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: () => input.text = suggestion,
                                      icon: const Icon(
                                        Icons.arrow_forward,
                                        size: 16,
                                      ),
                                      label: Text(
                                        suggestion,
                                        textAlign: TextAlign.left,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        alignment: Alignment.centerLeft,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      for (final turn in turns)
                        Align(
                          alignment: turn.role == 'user'
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .86,
                            ),
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: turn.role == 'user'
                                  ? const Color(0xffe8efe5)
                                  : const Color(0xfff1f5ef),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: Radius.circular(
                                  turn.role == 'user' ? 16 : 4,
                                ),
                                bottomRight: Radius.circular(
                                  turn.role == 'user' ? 4 : 16,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      turn.role == 'assistant'
                                          ? Icons.spa_outlined
                                          : Icons.person_outline,
                                      size: 15,
                                      color: forest,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        turn.role == 'assistant'
                                            ? 'DRAVYASETU ASSISTANT'
                                            : 'YOU',
                                        style: const TextStyle(
                                          fontSize: 9,
                                          letterSpacing: 1,
                                          color: sage,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (turn.createdAt != null)
                                      Text(
                                        _chatTime(turn.createdAt!),
                                        style: const TextStyle(
                                          color: muted,
                                          fontSize: 10,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (turn.role == 'assistant')
                                  _markdownAnswer(turn.content)
                                else
                                  SelectableText(turn.content),
                                if (turn.sources.isNotEmpty) ...[
                                  const Divider(height: 20),
                                  const Text(
                                    'Sources returned',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                  for (final source in turn.sources)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        '${source.title} · ${source.reference}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: muted,
                                        ),
                                      ),
                                    ),
                                ],
                                if (turn.audioUrl != null)
                                  TextButton.icon(
                                    onPressed: () =>
                                        audio.play(UrlSource(turn.audioUrl!)),
                                    icon: const Icon(Icons.volume_up),
                                    label: const Text('Play spoken reply'),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (busy)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: LinearProgressIndicator(minHeight: 2),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    children: [
                      TextField(
                        controller: input,
                        maxLength: 4000,
                        minLines: 2,
                        maxLines: 3,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => send(),
                        decoration: InputDecoration(
                          hintText: 'Ask about medicinal plants…',
                          filled: true,
                          fillColor: const Color(0xfff8f9f4),
                          counterText: '',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: line),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: line),
                          ),
                          contentPadding: const EdgeInsets.all(13),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          IconButton(
                            tooltip: recording
                                ? 'Stop recording'
                                : 'Voice question',
                            onPressed: busy
                                ? null
                                : recording
                                ? stopVoice
                                : startVoice,
                            icon: Icon(
                              recording
                                  ? Icons.stop_circle_outlined
                                  : Icons.mic_none,
                            ),
                          ),
                          const Text(
                            'Voice',
                            style: TextStyle(color: muted, fontSize: 11),
                          ),
                          const Spacer(),
                          const Text(
                            'Spoken reply',
                            style: TextStyle(color: muted, fontSize: 11),
                          ),
                          Switch(
                            value: spoken,
                            onChanged: (value) =>
                                setState(() => spoken = value),
                          ),
                          IconButton.filled(
                            tooltip: 'Send question',
                            onPressed: busy || recording ? null : send,
                            icon: const Icon(Icons.send),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Widget _markdownAnswer(String content) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    for (final rawLine in content.split(RegExp(r'\r?\n'))) ...[
      if (rawLine.trim().isEmpty)
        const SizedBox(height: 7)
      else
        _markdownLine(rawLine),
    ],
  ],
);

Widget _markdownLine(String rawLine) {
  final line = rawLine.trimLeft();
  final heading = RegExp(r'^#{1,6}\s+').firstMatch(line);
  final bullet = RegExp(r'^(?:[-+*]|\d+[.)])\s+').firstMatch(line);
  final text = line.substring((heading ?? bullet)?.end ?? 0);
  final style = heading != null
      ? const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)
      : const TextStyle(height: 1.5);
  final spans = <InlineSpan>[];
  var offset = 0;
  for (final match in RegExp(r'\*\*([^*]+)\*\*').allMatches(text)) {
    if (match.start > offset)
      spans.add(TextSpan(text: text.substring(offset, match.start)));
    spans.add(
      TextSpan(
        text: match.group(1),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
    offset = match.end;
  }
  if (offset < text.length) spans.add(TextSpan(text: text.substring(offset)));
  if (spans.isEmpty) spans.add(TextSpan(text: text));
  return Padding(
    padding: EdgeInsets.only(left: bullet == null ? 0 : 10, bottom: 5),
    child: SelectableText.rich(
      TextSpan(
        style: style,
        children: [
          if (bullet != null)
            TextSpan(
              text: RegExp(r'^\d').hasMatch(line)
                  ? '${line.substring(0, bullet.end)}'
                  : '• ',
            ),
          ...spans,
        ],
      ),
    ),
  );
}

Widget _formattedAnswer(String content) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    for (final line in content.split(RegExp(r'\r?\n'))) ...[
      if (line.trim().isEmpty)
        const SizedBox(height: 5)
      else if (RegExp(r'^(\s*[-+*]|\s*\d+[.)])\s+').hasMatch(line))
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 4),
          child: SelectableText(
            '• ${line.replaceFirst(RegExp(r'^\s*(?:[-+*]|\d+[.)])\s+'), '')}',
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: SelectableText(line),
        ),
    ],
  ],
);

String _chatTime(String value) {
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return '';
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
}

class QuickAssistantSheet extends ConsumerStatefulWidget {
  const QuickAssistantSheet({super.key, required this.onOpenFullAssistant});
  final VoidCallback onOpenFullAssistant;

  @override
  ConsumerState<QuickAssistantSheet> createState() =>
      _QuickAssistantSheetState();
}

class _QuickAssistantSheetState extends ConsumerState<QuickAssistantSheet> {
  final input = TextEditingController();
  final turns = <ChatTurn>[];
  String? session, error;
  bool busy = false;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final question = input.text.trim();
    if (question.isEmpty || busy) return;
    input.clear();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await ref
          .read(apiProvider)
          .sendChat(
            session: session,
            message: question,
            language: 'en',
            audio: false,
          );
      session = response['session_id'] as String?;
      final createdAt = DateTime.now().toIso8601String();
      turns
        ..add(ChatTurn(role: 'user', content: question, createdAt: createdAt))
        ..add(
          ChatTurn(
            role: 'assistant',
            content: response['answer'] as String? ?? '',
            createdAt: createdAt,
            sources: ((response['sources'] as List?) ?? const [])
                .whereType<Map>()
                .map((x) => SourceRef.fromJson(Map<String, dynamic>.from(x)))
                .toList(),
          ),
        );
    } catch (e) {
      input.text = question;
      error = apiErrorMessage(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedPadding(
    duration: const Duration(milliseconds: 180),
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .82,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
            child: Row(
              children: [
                const Icon(Icons.chat_bubble_outline, color: forest, size: 19),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    'Knowledge assistant',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  tooltip: 'Open full assistant',
                  onPressed: widget.onOpenFullAssistant,
                  icon: const Icon(Icons.open_in_full),
                ),
                IconButton(
                  tooltip: 'Close chatbot',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: turns.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      const Text(
                        'Ask a question about medicinal plants.',
                        style: TextStyle(color: muted, height: 1.5),
                      ),
                      const SizedBox(height: 10),
                      for (final suggestion in const [
                        'What can you tell me about Tulasi?',
                        'How can I identify a medicinal plant?',
                      ])
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () =>
                                setState(() => input.text = suggestion),
                            icon: const Icon(Icons.arrow_forward, size: 15),
                            label: Text(suggestion),
                          ),
                        ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: turns.length,
                    itemBuilder: (context, index) {
                      final turn = turns[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(13),
                        color: turn.role == 'assistant'
                            ? const Color(0xfff1f5ef)
                            : const Color(0xffeef2e9),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              turn.role == 'assistant'
                                  ? 'DRAVYASETU ASSISTANT'
                                  : 'YOU',
                              style: const TextStyle(
                                color: sage,
                                fontSize: 9,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 5),
                            _formattedAnswer(turn.content),
                            if (turn.sources.isNotEmpty) ...[
                              const Divider(),
                              const Text(
                                'Sources returned',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              for (final source in turn.sources)
                                Text(
                                  '${source.title} · ${source.reference}',
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
          if (busy) const LinearProgressIndicator(minHeight: 2),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: messageBox(error!),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    maxLines: 3,
                    minLines: 1,
                    maxLength: 4000,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => send(),
                    decoration: const InputDecoration(
                      hintText: 'Ask a question…',
                      border: OutlineInputBorder(),
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send question',
                  onPressed: busy ? null : send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileState();
}

class _ProfileState extends ConsumerState<ProfileScreen> {
  bool resetting = false;
  String? error;

  Future<void> startReset(String email) async {
    setState(() {
      resetting = true;
      error = null;
    });
    try {
      await ref.read(apiProvider).forgot(email);
      if (mounted)
        context.push(
          '/forgot?email=${Uri.encodeComponent(email)}&codeSent=true',
        );
    } catch (e) {
      if (mounted) setState(() => error = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).value;
    return PageFrame(
      kicker: 'ACCOUNT',
      title: 'Your account',
      subtitle: 'Account details provided by the DravyaSetu API.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: const Color(0xffe4ebdf),
            child: Text(
              user?.email.isNotEmpty == true
                  ? user!.email[0].toUpperCase()
                  : 'D',
              style: const TextStyle(color: forest, fontSize: 20),
            ),
          ),
          const SizedBox(height: 20),
          detailRow('Email', user?.email ?? ''),
          detailRow('Account ID', '${user?.id ?? ''}'),
          detailRow('Role', user?.role ?? ''),
          detailRow(
            'Email verification',
            user?.verified == true ? 'Email verified' : 'Email not verified',
          ),
          detailRow('Created', _accountCreated(user?.createdAt ?? '')),
          const SizedBox(height: 14),
          messageBox(
            'Password recovery starts with a code sent to your registered email. Profile edits and account deletion are not currently available.',
            error: false,
          ),
          if (error != null) messageBox(error!),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: user == null || resetting
                ? null
                : () => startReset(user.email),
            icon: const Icon(Icons.key_outlined),
            label: Text(resetting ? 'Starting reset…' : 'Reset password'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              try {
                await ref.read(authProvider.notifier).signOut();
              } catch (_) {}
              if (context.mounted) context.go('/login');
            },
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

String _accountCreated(String value) {
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return value.isEmpty ? '—' : value;
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}
