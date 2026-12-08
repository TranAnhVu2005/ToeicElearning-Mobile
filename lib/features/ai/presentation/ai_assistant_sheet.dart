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

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../auth/application/auth_controller.dart';
import '../data/ai_repository.dart';

Future<void> Function()? _stopNunaMedia;

/// Dừng toàn bộ micro, ghi âm và phát âm thanh TTS của Trợ lý AI Nuna (được gọi khi vào phòng thi).
Future<void> stopAiAssistantMedia() async {
  await _stopNunaMedia?.call();
}

class AiMessage {
  const AiMessage({required this.role, required this.content});
  final String role;
  final String content;
}

/// Mở khung chat Trợ lý AI Nuna dạng BottomSheet.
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

/// Ảnh đại diện tròn của linh vật Nuna (Toby), dùng thống nhất cho nút nổi, header chat và nút hỏi nhanh.
class NunaAvatar extends StatelessWidget {
  const NunaAvatar({
    super.key,
    this.size = 40,
    this.assetPath = AppAssets.tobyUsingLaptop,
    this.showOnlineDot = true,
  });

  final double size;
  final String assetPath;
  final bool showOnlineDot;

  @override
  Widget build(BuildContext context) {
    final dotSize = (size * 0.24).clamp(8.0, 13.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(
                color: EditorialColors.lineLight,
                width: 1.5,
              ),
            ),
            child: ClipOval(
              child: Padding(
                padding: EdgeInsets.all(size >= 48 ? 4 : 3),
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          if (showOnlineDot)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF22C55E),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Nút nổi tròn mở Trợ lý AI Nuna với hình linh vật Toby giống phiên bản web (đạt chuẩn >= 48x48dp).
class NunaFloatingButton extends StatelessWidget {
  const NunaFloatingButton({
    super.key,
    this.heroTag,
    this.tooltip = 'Hỏi Trợ lý Nuna',
    required this.onPressed,
  });

  final Object? heroTag;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: Tooltip(
      message: tooltip,
      child: Material(
        shape: const CircleBorder(),
        color: Colors.white,
        elevation: 6,
        shadowColor: Colors.black26,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: const SizedBox(
            width: 56,
            height: 56,
            child: NunaAvatar(
              size: 56,
              assetPath: AppAssets.tobyMainCheering,
              showOnlineDot: true,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Lớp phủ gắn nút mở Trợ lý AI Nuna trên các màn hình ngoài `ShellRoute` (Login, Register, Contact, PaymentResult).
class AiAssistantOverlay extends StatelessWidget {
  const AiAssistantOverlay({super.key, required this.child, this.pageContext});
  final Widget child;
  final String? pageContext;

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
        child: NunaFloatingButton(
          heroTag: 'nuna_route_fab',
          tooltip: 'Hỏi Trợ lý Nuna',
          onPressed: () =>
              showAiAssistantSheet(context, pageContext: pageContext),
        ),
      ),
    ],
  );
}

/// Khung trò chuyện Trợ lý AI Nuna:
/// - Hỏi đáp văn bản (`POST /api/ai/chat`) kèm ngữ cảnh `resultId`, `questionId`, `questionNumber`, `pageContext`.
/// - 1 nút Micro duy nhất: ưu tiên `SpeechToText` trực tiếp, tự động chuyển sang ghi âm WAV 16kHz mono (`POST /api/ai/voice-chat`)
///   khi thiết bị không hỗ trợ STT (tránh xung đột micro phần cứng).
/// - Đọc thành tiếng qua máy chủ (`POST /api/ai/tts`) kèm fallback `FlutterTts`, có nút Đọc/Dừng trên từng câu trả lời.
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
  List<String> _suggestions = const [
    'Giải thích đáp án',
    'Từ vựng và Ngữ pháp',
    'Mẹo tránh bẫy',
  ];

  bool _sending = false;
  bool _recording = false;
  bool _usingWavFallback = false;
  bool _autoRead = false;
  String _language = 'vi-VN';
  String _recognized = '';
  Timer? _recordTimer;
  Timer? _silenceTimer;
  String? _recordPath;
  int _ttsSessionId = 0;
  int? _speakingIndex;

  late final Future<void> Function() _stopCallback = _stopMedia;

  @override
  void initState() {
    super.initState();
    _stopNunaMedia = _stopCallback;
    _messages.add(
      const AiMessage(
        role: 'assistant',
        content:
            'Chào bạn, mình là Nuna. Bạn muốn hỏi gì về TOEIC hoặc bài học hôm nay?',
      ),
    );
    _tts.awaitSpeakCompletion(true);
  }

  @override
  void dispose() {
    if (identical(_stopNunaMedia, _stopCallback)) _stopNunaMedia = null;
    _recordTimer?.cancel();
    _silenceTimer?.cancel();
    _ttsSessionId++;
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
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _ttsSessionId++;
    if (_recording) {
      if (_usingWavFallback) {
        final path = await _recorder.stop();
        final filePath = path ?? _recordPath;
        if (filePath != null) {
          await File(filePath).delete().catchError((_) => File(filePath));
        }
        _recordPath = null;
      } else {
        await _speech.stop();
      }
      _recording = false;
    }
    await _player.stop();
    await _tts.stop();
    if (mounted) {
      setState(() => _speakingIndex = null);
    }
  }

  Future<void> _sendText([String? message]) async {
    final text = (message ?? _input.text).trim();
    if (text.isEmpty || _sending) return;

    // Tạo history trước khi thêm câu hỏi hiện tại để không gửi trùng lượt mới nhất.
    final previous = List<AiMessage>.from(_messages);
    setState(() {
      _messages.add(AiMessage(role: 'user', content: text));
      _input.clear();
      _sending = true;
    });
    _scrollToEnd();

    try {
      final response = await ref.read(aiRepositoryProvider).chat({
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

      final reply = (response['reply'] ?? '').toString().trim();
      if (reply.isEmpty) {
        throw const FormatException('Phản hồi Nuna không có nội dung.');
      }

      final followUps = response['suggestedFollowUps'];
      final nextSuggestions = followUps is List
          ? followUps.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
          : const <String>[];

      setState(() {
        _messages.add(AiMessage(role: 'assistant', content: reply));
        if (nextSuggestions.isNotEmpty) {
          _suggestions = nextSuggestions;
        }
      });

      if (_autoRead) {
        unawaited(_speak(reply, messageIndex: _messages.length - 1));
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _messages.add(
            AiMessage(
              role: 'assistant',
              content:
                  'Mình chưa gửi được câu trả lời lúc này.\n\n${parseApiError(e)}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToEnd();
    }
  }

  Future<void> _toggleMicrophone() async {
    if (_recording) {
      await _finishVoiceCapture();
      return;
    }

    if (ref.read(authControllerProvider).valueOrNull == null) {
      AppFeedback.toast(
        context,
        'Đăng nhập để sử dụng tính năng giọng nói cùng Nuna.',
        type: FeedbackType.warning,
      );
      return;
    }

    _recognized = '';
    try {
      // Ưu tiên SpeechToText trước để nhận diện thời gian thực; nếu thiết bị không hỗ trợ mới ghi âm WAV.
      final speechReady = await _speech.initialize(
        onError: (_) {},
      );
      if (speechReady) {
        _usingWavFallback = false;
        setState(() => _recording = true);
        await _speech.listen(
          listenOptions: SpeechListenOptions(
            localeId: _language,
            listenFor: const Duration(seconds: 45),
            pauseFor: const Duration(seconds: 2),
          ),
          onResult: (result) {
            if (!mounted) return;
            setState(() => _recognized = result.recognizedWords);
            _silenceTimer?.cancel();
            if (result.finalResult && _recognized.trim().isNotEmpty) {
              unawaited(_finishVoiceCapture());
            } else if (_recognized.trim().isNotEmpty) {
              _silenceTimer = Timer(
                const Duration(milliseconds: 1800),
                () => unawaited(_finishVoiceCapture()),
              );
            }
          },
        );
        _recordTimer = Timer(
          const Duration(seconds: 45),
          () => unawaited(_finishVoiceCapture()),
        );
        return;
      }

      // Fallback sang ghi âm 16kHz mono PCM WAV gửi `POST /api/ai/voice-chat`.
      if (!await _recorder.hasPermission()) {
        if (mounted) {
          AppFeedback.toast(
            context,
            'Cần cấp quyền micro để ghi âm.',
            type: FeedbackType.warning,
          );
        }
        return;
      }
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
      _usingWavFallback = true;
      _recordPath = path;
      setState(() => _recording = true);
      _recordTimer = Timer(
        const Duration(seconds: 45),
        () => unawaited(_finishVoiceCapture()),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _recording = false);
        AppFeedback.toast(
          context,
          parseApiError(e, fallback: 'Không thể khởi động micro.'),
          type: FeedbackType.error,
        );
      }
    }
  }

  Future<void> _finishVoiceCapture() async {
    if (!_recording) return;
    _recordTimer?.cancel();
    _recordTimer = null;
    _silenceTimer?.cancel();
    _silenceTimer = null;

    if (!_usingWavFallback) {
      await _speech.stop();
      if (mounted) setState(() => _recording = false);
      final transcript = _recognized.trim();
      if (transcript.isEmpty) {
        if (mounted) {
          AppFeedback.toast(
            context,
            'Mình chưa nghe rõ câu hỏi, bạn nói lại nhé.',
            type: FeedbackType.info,
          );
        }
        return;
      }
      await _sendText(transcript);
      return;
    }

    try {
      final path = await _recorder.stop() ?? _recordPath;
      if (mounted) setState(() => _recording = false);
      if (path == null) throw const FormatException('Không có tệp ghi âm.');

      final file = File(path);
      final length = await file.length();
      if (length == 0 || length > 4 * 1024 * 1024) {
        await file.delete().catchError((_) => file);
        throw const FormatException('Audio phải nhỏ hơn hoặc bằng 4 MiB.');
      }

      // Tạo lịch sử hội thoại trước khi gửi lượt giọng nói hiện tại.
      final history = _messages
          .map((m) => {'role': m.role, 'content': m.content})
          .toList();
      setState(() => _sending = true);
      _scrollToEnd();

      final response = await ref.read(aiRepositoryProvider).voiceChat(
        audioPath: path,
        resultId: widget.resultId,
        questionId: widget.questionId,
        questionNumber: widget.questionNumber,
        pageContext: widget.pageContext,
        historyJson: jsonEncode(history),
        languageHint: _language,
      );

      final reply = (response['reply'] ?? '').toString().trim();
      final serverTranscript = (response['userTranscript'] ?? '')
          .toString()
          .trim();

      setState(() {
        if (serverTranscript.isNotEmpty) {
          _messages.add(AiMessage(role: 'user', content: serverTranscript));
        }
        if (reply.isNotEmpty) {
          _messages.add(AiMessage(role: 'assistant', content: reply));
        }
      });

      if (reply.isEmpty) {
        throw const FormatException('Phản hồi giọng nói không có nội dung.');
      }
      if (_autoRead) {
        unawaited(_speak(reply, messageIndex: _messages.length - 1));
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(
          context,
          parseApiError(e, fallback: 'Không gửi được giọng nói.'),
          type: FeedbackType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _recording = false;
          _sending = false;
        });
      }
      final path = _recordPath;
      if (path != null) {
        await File(path).delete().catchError((_) => File(path));
      }
      _recordPath = null;
      _scrollToEnd();
    }
  }

  Future<void> _speak(String text, {required int messageIndex}) async {
    // Nếu đang đọc chính tin nhắn này thì dừng lại.
    if (_speakingIndex == messageIndex) {
      await _stopMedia();
      return;
    }

    await _stopMedia();
    final sessionId = ++_ttsSessionId;
    if (mounted) setState(() => _speakingIndex = messageIndex);

    final language = _language == 'vi-VN' ? 'vi' : 'en';
    final cleanText = stripMarkdownForTts(text);
    final chunks = splitTtsText(cleanText, 220);
    if (chunks.isEmpty) {
      if (mounted) setState(() => _speakingIndex = null);
      return;
    }

    try {
      for (final chunk in chunks) {
        if (sessionId != _ttsSessionId || !mounted) return;
        final bytes = await ref.read(aiRepositoryProvider).tts(chunk, language);
        if (sessionId != _ttsSessionId || !mounted) return;
        final path =
            '${Directory.systemTemp.path}${Platform.pathSeparator}nuna_tts_${const Uuid().v4()}.mp3';
        await File(path).writeAsBytes(bytes, flush: true);
        try {
          await _player.setFilePath(path);
          if (sessionId != _ttsSessionId || !mounted) return;
          await _player.play();
        } finally {
          await File(path).delete().catchError((_) => File(path));
        }
      }
    } catch (_) {
      try {
        await _tts.setLanguage(_language);
        for (final chunk in chunks) {
          if (sessionId != _ttsSessionId || !mounted) return;
          await _tts.speak(chunk);
        }
      } catch (e) {
        if (mounted && sessionId == _ttsSessionId) {
          AppFeedback.toast(
            context,
            parseApiError(e, fallback: 'Không phát được giọng đọc.'),
            type: FeedbackType.warning,
          );
        }
      }
    } finally {
      if (mounted && sessionId == _ttsSessionId) {
        setState(() => _speakingIndex = null);
      }
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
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
              AppAssets.nunaChatBg,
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
                      for (var i = 0; i < _messages.length; i++)
                        _messageBubble(_messages[i], i),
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
        const NunaAvatar(
          size: 40,
          assetPath: AppAssets.tobyUsingLaptop,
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
          onPressed: () {
            unawaited(_stopMedia());
            Navigator.pop(context);
          },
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

  Widget _messageBubble(AiMessage message, int index) {
    final isUser = message.role == 'user';
    final isSpeaking = _speakingIndex == index;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .86,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser ? EditorialColors.accent : Colors.white,
          border: isUser ? null : Border.all(color: EditorialColors.line),
          borderRadius: BorderRadius.circular(16),
        ),
        child: isUser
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
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Nuna',
                        style: TextStyle(
                          fontSize: 11,
                          color: EditorialColors.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () =>
                            _speak(message.content, messageIndex: index),
                        icon: Icon(
                          isSpeaking ? Icons.stop : Icons.volume_up_outlined,
                          size: 16,
                        ),
                        label: Text(isSpeaking ? 'Dừng' : 'Đọc'),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: message.content),
                          );
                          if (mounted) {
                            AppFeedback.toast(
                              context,
                              'Đã sao chép câu trả lời.',
                              type: FeedbackType.success,
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_outlined, size: 16),
                        label: const Text('Chép'),
                      ),
                    ],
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
                      ? (_recognized.isNotEmpty
                            ? _recognized
                            : 'Đang lắng nghe…')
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
        const SizedBox(height: 6),
        Row(
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'vi-VN', label: Text('Tiếng Việt')),
                ButtonSegment(value: 'en-US', label: Text('Tiếng Anh')),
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

/// Loại bỏ ký tự Markdown cơ bản trước khi gửi sang dịch vụ TTS để giọng đọc tự nhiên hơn.
String stripMarkdownForTts(String text) => text
    .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
    .replaceAll(RegExp(r'`([^`]*)`'), r'$1')
    .replaceAll(RegExp(r'[#*_~>]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Chia nhỏ văn bản thành từng đoạn ngắn (`<= maximum` ký tự) theo ranh giới câu.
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
    if (current.isEmpty) {
      current = remaining;
    } else if (current.length + remaining.length + 1 <= maximum) {
      current = '$current $remaining';
    } else {
      chunks.add(current);
      current = remaining;
    }
  }
  if (current.isNotEmpty) chunks.add(current);
  return chunks;
}
