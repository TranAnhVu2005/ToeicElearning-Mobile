// ignore_for_file: curly_braces_in_flow_control_structures

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../auth/application/auth_controller.dart';

Future<void> Function()? _stopNunaMedia;

Future<void> stopAiAssistantMedia() async {
  await _stopNunaMedia?.call();
}

class AiMessage {
  const AiMessage({required this.role, required this.content});
  final String role;
  final String content;
}

Future<void> showAiAssistantSheet(
  BuildContext context, {
  String? resultId,
  String? questionId,
  int? questionNumber,
  String? pageContext,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  builder: (_) => AiAssistantSheet(
    resultId: resultId,
    questionId: questionId,
    questionNumber: questionNumber,
    pageContext: pageContext,
  ),
);

class AiAssistantOverlay extends StatelessWidget {
  const AiAssistantOverlay({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: child),
      Positioned(
        right: 16,
        bottom:
            16 +
            MediaQuery.paddingOf(context).bottom +
            MediaQuery.viewInsetsOf(context).bottom,
        child: FloatingActionButton(
          heroTag: 'nuna_route_fab',
          tooltip: 'Hỏi Trợ lý Nuna',
          onPressed: () => showAiAssistantSheet(context),
          child: const Icon(Icons.smart_toy_outlined),
        ),
      ),
    ],
  );
}

class AiAssistantSheet extends ConsumerStatefulWidget {
  const AiAssistantSheet({
    super.key,
    this.resultId,
    this.questionId,
    this.questionNumber,
    this.pageContext,
  });
  final String? resultId;
  final String? questionId;
  final int? questionNumber;
  final String? pageContext;

  @override
  ConsumerState<AiAssistantSheet> createState() => _AiAssistantSheetState();
}

class _AiAssistantSheetState extends ConsumerState<AiAssistantSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _recorder = AudioRecorder();
  final _speech = SpeechToText();
  final _player = AudioPlayer();
  final _tts = FlutterTts();
  final List<AiMessage> _messages = [];
  final List<String> _suggestions = const [
    'Giải thích đáp án',
    'Từ vựng & Ngữ pháp',
    'Mẹo tránh bẫy',
  ];
  bool _sending = false, _recording = false, _autoRead = false;
  String _language = 'vi-VN', _recognized = '';
  Timer? _recordTimer;
  String? _recordPath;
  late final Future<void> Function() _stopCallback = _stopMedia;

  @override
  void initState() {
    super.initState();
    _stopNunaMedia = _stopCallback;
    _messages.add(
      const AiMessage(
        role: 'assistant',
        content: 'Chào bạn, mình là Nuna. Bạn muốn hỏi gì về TOEIC hoặc bài học hôm nay?',
      ),
    );
    _tts.awaitSpeakCompletion(true);
  }

  @override
  void dispose() {
    if (identical(_stopNunaMedia, _stopCallback)) _stopNunaMedia = null;
    _recordTimer?.cancel();
    _input.dispose();
    _scroll.dispose();
    _recorder.dispose();
    _player.dispose();
    _tts.stop();
    super.dispose();
  }

  Future<void> _stopMedia() async {
    _recordTimer?.cancel();
    _recordTimer = null;
    if (_recording) {
      await _speech.stop();
      final path = await _recorder.stop();
      _recording = false;
      final filePath = path ?? _recordPath;
      if (filePath != null)
        await File(filePath).delete().catchError((_) => File(filePath));
      _recordPath = null;
    }
    await _player.stop();
    await _tts.stop();
  }

  Future<void> _sendText([String? message]) async {
    final text = (message ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    final previous = List<AiMessage>.from(_messages);
    setState(() {
      _messages.add(AiMessage(role: 'user', content: text));
      _input.clear();
      _sending = true;
    });
    _scrollToEnd();
    try {
      final response = await ref.read(authRepositoryProvider).aiChat({
        'message': text,
        if (widget.resultId != null) 'resultId': widget.resultId,
        if (widget.questionId != null) 'questionId': widget.questionId,
        if (widget.questionNumber != null)
          'questionNumber': widget.questionNumber,
        if (widget.pageContext != null) 'pageContext': widget.pageContext,
        'history': [
          for (final entry in previous)
            {'role': entry.role, 'content': entry.content},
        ],
      });
      final reply = _replyText(response);
      if (reply.isEmpty)
        throw const FormatException('Phản hồi Nuna không có nội dung.');
      setState(
        () => _messages.add(AiMessage(role: 'assistant', content: reply)),
      );
      if (_autoRead) unawaited(_speak(reply));
    } catch (e) {
      if (mounted) {
        setState(
          () => _messages.add(
            AiMessage(
              role: 'assistant',
              content:
                  'Mình chưa gửi được câu trả lời. Bạn thử lại nhé.\n\n`$e`',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToEnd();
    }
  }

  String _replyText(Map<String, dynamic> response) {
    for (final key in [
      'assistantMessage',
      'reply',
      'answer',
      'response',
      'content',
      'message',
      'text',
    ]) {
      final value = response[key];
      if (value is String && value.trim().isNotEmpty) return value;
    }
    for (final value in response.values) {
      if (value is Map) {
        final nested = Map<String, dynamic>.from(value);
        final text = _replyText(nested);
        if (text.isNotEmpty) return text;
      }
    }
    return '';
  }

  Future<void> _toggleMicrophone() async {
    if (_recording) {
      await _stopAndSendVoice();
      return;
    }
    if (ref.read(authControllerProvider).valueOrNull == null) {
      _showNotice('Đăng nhập để sử dụng micro Nuna.');
      return;
    }
    try {
      if (!await _recorder.hasPermission()) {
        _showNotice('Cần cấp quyền micro để ghi âm.');
        return;
      }
      final speechReady = await _speech.initialize(
        onError: (error) {
          if (mounted) _showNotice('Nhận diện giọng nói: ${error.errorMsg}');
        },
      );
      final path =
          '${Directory.systemTemp.path}${Platform.pathSeparator}nuna_${const Uuid().v4()}.wav';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: path,
      );
      _recordPath = path;
      _recognized = '';
      setState(() => _recording = true);
      if (speechReady) {
        await _speech.listen(
          listenOptions: SpeechListenOptions(
            localeId: _language,
            listenFor: const Duration(seconds: 45),
            pauseFor: const Duration(seconds: 4),
          ),
          onResult: (result) {
            if (mounted) setState(() => _recognized = result.recognizedWords);
          },
        );
      }
      _recordTimer = Timer(const Duration(seconds: 45), _stopAndSendVoice);
    } catch (e) {
      if (mounted) setState(() => _recording = false);
      _showNotice('Không thể bắt đầu ghi âm: $e');
    }
  }

  Future<void> _stopAndSendVoice() async {
    if (!_recording) return;
    _recordTimer?.cancel();
    _recordTimer = null;
    try {
      await _speech.stop();
      final path = await _recorder.stop() ?? _recordPath;
      if (mounted) setState(() => _recording = false);
      if (path == null) throw const FormatException('Không có tệp ghi âm.');
      final file = File(path);
      final length = await file.length();
      if (length == 0 || length > 4 * 1024 * 1024) {
        await file.delete().catchError((_) => file);
        throw const FormatException('Audio phải nhỏ hơn hoặc bằng 4 MiB.');
      }
      final transcript = _recognized.trim();
      if (transcript.isNotEmpty)
        setState(
          () => _messages.add(AiMessage(role: 'user', content: transcript)),
        );
      setState(() => _sending = true);
      _scrollToEnd();
      final history = _messages
          .map((m) => {'role': m.role, 'content': m.content})
          .toList();
      final response = await ref
          .read(authRepositoryProvider)
          .aiVoiceChat(
            audioPath: path,
            resultId: widget.resultId,
            questionId: widget.questionId,
            questionNumber: widget.questionNumber,
            pageContext: widget.pageContext,
            historyJson: jsonEncode(history),
            languageHint: _language,
            clientTranscript: transcript,
          );
      final reply = _replyText(response);
      final serverTranscript = (response['userTranscript'] ?? transcript)
          .toString();
      setState(() {
        if (transcript.isEmpty && serverTranscript.isNotEmpty)
          _messages.add(AiMessage(role: 'user', content: serverTranscript));
        if (reply.isNotEmpty)
          _messages.add(AiMessage(role: 'assistant', content: reply));
      });
      if (reply.isEmpty)
        throw const FormatException('Phản hồi giọng nói không có nội dung.');
      if (_autoRead) unawaited(_speak(reply));
    } catch (e) {
      _showNotice('Không gửi được giọng nói: $e');
    } finally {
      if (mounted)
        setState(() {
          _recording = false;
          _sending = false;
        });
      final path = _recordPath;
      if (path != null) await File(path).delete().catchError((_) => File(path));
      _recordPath = null;
      _scrollToEnd();
    }
  }

  Future<void> _speak(String text) async {
    final language = _language == 'vi-VN' ? 'vi' : 'en';
    final chunks = splitTtsText(text, 220);
    if (chunks.isEmpty) return;
    try {
      for (final chunk in chunks) {
        final bytes = await ref
            .read(authRepositoryProvider)
            .aiTts(chunk, language);
        final path =
            '${Directory.systemTemp.path}${Platform.pathSeparator}nuna_tts_${const Uuid().v4()}.mp3';
        await File(path).writeAsBytes(bytes, flush: true);
        try {
          await _player.setFilePath(path);
          await _player.play();
        } finally {
          await File(path).delete().catchError((_) => File(path));
        }
      }
    } catch (_) {
      try {
        await _tts.setLanguage(_language);
        for (final chunk in chunks) {
          await _tts.speak(chunk);
        }
      } catch (e) {
        _showNotice('Không phát được giọng đọc: $e');
      }
    }
  }

  void _showNotice(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients)
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedPadding(
    duration: const Duration(milliseconds: 180),
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: FractionallySizedBox(
      heightFactor: .92,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/ai/anh_cho_ban_sung.jpg',
              fit: BoxFit.cover,
            ),
            ColoredBox(color: Colors.white.withValues(alpha: .92)),
            Column(
              children: [
                _header(),
                if (widget.questionNumber != null) _contextBanner(),
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final suggestion in _suggestions)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            label: Text(suggestion),
                            onPressed: _sending
                                ? null
                                : () => _sendText(suggestion),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.all(12),
                    children: [
                      for (final message in _messages) _messageBubble(message),
                      if (_sending)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                _composer(),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Widget _header() => Container(
    height: 62,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    color: Colors.white.withValues(alpha: .96),
    child: Row(
      children: [
        const CircleAvatar(
          backgroundColor: EditorialColors.accentSoft,
          child: Text('🐶'),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Trợ lý Nuna',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Giải đáp TOEIC và hướng dẫn học tập',
                style: TextStyle(fontSize: 12, color: EditorialColors.muted),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Đóng',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close),
        ),
      ],
    ),
  );

  Widget _contextBanner() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    color: EditorialColors.accentSoft,
    child: Text(
      'Đang hỏi về câu ${widget.questionNumber}${widget.resultId == null ? '' : ' · Kết quả ${widget.resultId}'}',
      style: const TextStyle(
        color: EditorialColors.accent,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _messageBubble(AiMessage message) {
    final user = message.role == 'user';
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .86,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: user ? EditorialColors.accent : Colors.white,
          border: user ? null : Border.all(color: EditorialColors.line),
          borderRadius: BorderRadius.circular(16),
        ),
        child: user
            ? Text(
                message.content,
                style: const TextStyle(color: Colors.white, height: 1.45),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MarkdownBody(
                    data: message.content,
                    selectable: true,
                    styleSheet: MarkdownStyleSheet(
                      p: const TextStyle(
                        color: EditorialColors.text,
                        height: 1.45,
                      ),
                      h1: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      h2: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      listBullet: const TextStyle(
                        color: EditorialColors.accent,
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'Sao chép',
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: message.content),
                        );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã sao chép câu trả lời.'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_outlined, size: 18),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _composer() => Container(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    color: Colors.white.withValues(alpha: .97),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                enabled: !_sending && !_recording,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendText(),
                decoration: InputDecoration(
                  hintText: _recording
                      ? 'Đang nghe… $_recognized'
                      : 'Nhập câu hỏi hoặc bấm Micro để nói…',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  suffixIcon: IconButton(
                    tooltip: _recording ? 'Dừng và gửi' : 'Micro',
                    onPressed: _sending ? null : _toggleMicrophone,
                    icon: Icon(
                      _recording ? Icons.stop_circle : Icons.mic,
                      color: _recording ? Colors.red : EditorialColors.accent,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Gửi',
              onPressed: _sending || _recording ? null : _sendText,
              icon: const Icon(Icons.send),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'vi-VN', label: Text('Mic Việt')),
                ButtonSegment(value: 'en-US', label: Text('Mic Anh')),
              ],
              selected: {_language},
              showSelectedIcon: false,
              onSelectionChanged: (values) =>
                  setState(() => _language = values.first),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => setState(() => _autoRead = !_autoRead),
              icon: Icon(
                _autoRead ? Icons.volume_up : Icons.volume_off,
                size: 18,
              ),
              label: Text(_autoRead ? 'Tự đọc: Bật' : 'Tự đọc'),
            ),
          ],
        ),
      ],
    ),
  );
}

List<String> splitTtsText(String text, int maximum) {
  final sentences = text.split(RegExp(r'(?<=[.!?])\s+'));
  final chunks = <String>[];
  var current = '';
  for (final sentence in sentences) {
    var remaining = sentence.trim();
    while (remaining.length > maximum) {
      final cut = remaining.lastIndexOf(' ', maximum);
      final end = cut > 0 ? cut : maximum;
      final head = remaining.substring(0, end).trim();
      if (current.isNotEmpty) {
        chunks.add(current);
        current = '';
      }
      chunks.add(head);
      remaining = remaining.substring(end).trim();
    }
    if (remaining.isEmpty) continue;
    if (current.isEmpty)
      current = remaining;
    else if (current.length + remaining.length + 1 <= maximum)
      current = '$current $remaining';
    else {
      chunks.add(current);
      current = remaining;
    }
  }
  if (current.isNotEmpty) chunks.add(current);
  return chunks;
}
