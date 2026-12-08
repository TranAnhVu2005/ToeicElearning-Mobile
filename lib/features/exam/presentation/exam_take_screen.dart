import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/theme/editorial_typography.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../ai/presentation/ai_assistant_sheet.dart';
import '../data/exam_repository.dart';

/// Màn hình Phòng thi TOEIC toàn màn hình (ẩn BottomNav và Trợ lý AI Nuna):
/// - Tự động khôi phục phiên `ACTIVE` (`restartActive: false`) khi mở lại hoặc mất mạng.
/// - Nhóm câu hỏi theo từng Part và từng `ContextQuestion` (audio/ảnh/đoạn văn hiển thị 1 lần cho cả cụm).
/// - Part 1 chỉ hiển thị A/B/C/D, Part 2 chỉ hiển thị A/B/C (không hiển thị nội dung phương án).
/// - Part 7 tự động tách các đoạn đọc ghép bằng `--- BÀI ĐỌC 2 ---` / `--- BÀI ĐỌC 3 ---`.
/// - Đồng bộ hàng đợi đáp án (`PATCH`) và nộp bài idempotent bằng `submissionKey` (UUID v4).
class ExamTakeScreen extends ConsumerStatefulWidget {
  const ExamTakeScreen({
    super.key,
    required this.testId,
    this.mode,
    this.partNumbers,
    this.durationMinutes,
    this.sourceResultId,
    this.assignmentId,
    this.questionIds = const [],
  });

  final String testId;
  final String? mode;
  final List<int>? partNumbers;
  final int? durationMinutes;
  final String? sourceResultId;
  final String? assignmentId;
  final List<String> questionIds;

  @override
  ConsumerState<ExamTakeScreen> createState() => _ExamTakeScreenState();
}

class _ExamTakeScreenState extends ConsumerState<ExamTakeScreen> {
  Map<String, dynamic> _session = {};
  Map<String, dynamic> _exam = {};
  List<Map<String, dynamic>> _contexts = [];
  List<Map<String, dynamic>> _questions = [];
  List<int> _availableParts = [];
  int _activePart = 1;

  final Map<String, String> _answers = {};
  final Map<String, String> _pending = {};
  final Map<String, GlobalKey> _questionKeys = {};
  final Set<String> _flaggedQuestionIds = {};

  final AudioPlayer _audio = AudioPlayer();
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  Duration _audioPosition = Duration.zero;
  Duration _audioDuration = Duration.zero;
  bool _audioPlaying = false;
  String? _playingUrl;

  SharedPreferences? _prefs;
  Timer? _clock;
  int _remaining = 0;
  int _elapsed = 0;
  bool _isCountdown = false;
  double _speed = 1.0;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _submitting = false;
  bool _allowPop = false;

  String get _sessionId => (_session['sessionId'] ?? '').toString();
  String get _snapshotKey => 'exam_draft_$_sessionId';
  int get _total => _questions.length;
  int get _answered => _answers.values.where((v) => v.isNotEmpty).length;

  @override
  void initState() {
    super.initState();
    // Dừng mọi luồng micro/TTS của Nuna ngay khi vào phòng thi.
    unawaited(stopAiAssistantMedia());
    _playerStateSub = _audio.playerStateStream.listen((state) {
      if (!mounted) return;
      final isPlaying =
          state.playing && state.processingState != ProcessingState.completed;
      if (_audioPlaying != isPlaying) {
        setState(() => _audioPlaying = isPlaying);
      }
      if (state.processingState == ProcessingState.completed) {
        unawaited(_audio.seek(Duration.zero));
        unawaited(_audio.pause());
      }
    });
    _positionSub = _audio.positionStream.listen((pos) {
      if (mounted) setState(() => _audioPosition = pos);
    });
    _durationSub = _audio.durationStream.listen((dur) {
      if (mounted && dur != null) setState(() => _audioDuration = dur);
    });
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final repository = ref.read(examRepositoryProvider);
      _exam = await repository.detail(widget.testId);
      _extractContextsAndQuestions(_exam);

      if (_questions.isEmpty) {
        throw const FormatException(
          'Đề thi không có câu hỏi cho lựa chọn này.',
        );
      }
      if (widget.sourceResultId != null && widget.questionIds.isEmpty) {
        throw const FormatException('Không có mã câu hỏi sai để luyện lại.');
      }

      _session = await repository.start(
        testId: widget.testId,
        partNumbers:
            widget.assignmentId == null && widget.sourceResultId == null
            ? widget.partNumbers
            : null,
        questionIds: widget.sourceResultId == null ? null : widget.questionIds,
        sourceResultId: widget.sourceResultId,
        assignmentId: widget.assignmentId,
      );

      for (final q in _questions) {
        final id = _qid(q);
        if (id.isNotEmpty) _questionKeys[id] = GlobalKey();
      }

      // Khôi phục đáp án từ server trước, sau đó hợp nhất bản nháp cục bộ chưa đồng bộ.
      final serverAnswers = _session['savedAnswers'];
      final serverAnswerMap = <String, String>{};
      if (serverAnswers is List) {
        for (final item in serverAnswers.whereType<Map>()) {
          final id = (item['questionId'] ?? '').toString();
          final answer = (item['selectedAnswer'] ?? '').toString();
          if (id.isNotEmpty && answer.isNotEmpty) {
            serverAnswerMap[id] = answer;
            _answers[id] = answer;
          }
        }
      }

      final saved = _prefs!.getString(_snapshotKey);
      if (saved != null) {
        try {
          final snapshot = jsonDecode(saved);
          if (snapshot is Map && snapshot['answers'] is Map) {
            for (final entry in (snapshot['answers'] as Map).entries) {
              final id = entry.key.toString();
              final answer = entry.value.toString();
              _answers[id] = answer;
              if (serverAnswerMap[id] != answer) _pending[id] = answer;
            }
          }
          if (snapshot is Map && snapshot['flaggedQuestions'] is List) {
            _flaggedQuestionIds.addAll(
              (snapshot['flaggedQuestions'] as List).map((id) => id.toString()),
            );
          }
        } catch (_) {
          // Bỏ qua nếu bản nháp cũ trong SharedPreferences bị lỗi định dạng JSON.
        }
      }

      final serverRemaining = (_session['remainingSeconds'] as num?)?.toInt();
      final serverElapsed = (_session['elapsedSeconds'] as num?)?.toInt() ?? 0;
      _elapsed = serverElapsed;

      if (serverRemaining != null && serverRemaining > 0) {
        _remaining = serverRemaining;
        _isCountdown = true;
      } else if (widget.durationMinutes != null &&
          widget.durationMinutes! > 0) {
        final limitSeconds = widget.durationMinutes! * 60;
        _remaining = (limitSeconds - serverElapsed).clamp(1, limitSeconds);
        _isCountdown = true;
      } else if (widget.partNumbers == null &&
          widget.sourceResultId == null &&
          widget.assignmentId == null &&
          widget.mode != 'part') {
        const fullSeconds = 7200;
        _remaining = (fullSeconds - serverElapsed).clamp(1, fullSeconds);
        _isCountdown = true;
      } else {
        _remaining = 0;
        _isCountdown = false;
      }

      _startClock();
      if (mounted) {
        setState(() => _loading = false);
      }
      if (_pending.isNotEmpty) unawaited(_flushAnswers());
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = parseApiError(e, fallback: 'Không thể mở phòng thi.');
          _loading = false;
        });
      }
    }
  }

  void _extractContextsAndQuestions(Map<String, dynamic> test) {
    final contextsRaw = test['contextQuestions'];
    if (contextsRaw is! List) {
      throw const FormatException('Phản hồi đề thi thiếu contextQuestions.');
    }

    final selectedParts = widget.partNumbers?.toSet();
    final selectedIds = widget.questionIds.toSet();

    final contexts = <Map<String, dynamic>>[];
    final questions = <Map<String, dynamic>>[];
    final partSet = <int>{};

    for (final rawContext in contextsRaw.whereType<Map>()) {
      final ctx = Map<String, dynamic>.from(rawContext);
      final partNumber = (ctx['partNumber'] as num?)?.toInt() ?? 1;
      if (selectedParts != null && !selectedParts.contains(partNumber)) {
        continue;
      }
      final rawQuestions = ctx['questions'];
      if (rawQuestions is! List) continue;

      final filteredQuestions = <Map<String, dynamic>>[];
      for (final rawQuestion in rawQuestions.whereType<Map>()) {
        final q = Map<String, dynamic>.from(rawQuestion);
        final questionId = (q['id'] ?? '').toString();
        if (questionId.isEmpty) continue;
        if (selectedIds.isNotEmpty && !selectedIds.contains(questionId)) {
          continue;
        }
        final enriched = <String, dynamic>{
          ...q,
          'questionId': questionId,
          'partNumber': partNumber,
          'contextQuestionId': ctx['id'],
        };
        filteredQuestions.add(enriched);
        questions.add(enriched);
      }

      if (filteredQuestions.isNotEmpty) {
        partSet.add(partNumber);
        contexts.add({...ctx, 'partNumber': partNumber, 'questions': filteredQuestions});
      }
    }

    _contexts = contexts;
    _questions = questions;
    _availableParts = partSet.toList()..sort();
    if (_availableParts.isNotEmpty) {
      _activePart = _availableParts.first;
    }
  }

  String _qid(Map<String, dynamic> q) => (q['questionId'] ?? q['id'] ?? '').toString();

  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_isCountdown) {
        if (_remaining <= 1) {
          timer.cancel();
          setState(() {
            _remaining = 0;
            _elapsed++;
          });
          _submit(auto: true);
        } else {
          setState(() {
            _remaining--;
            _elapsed++;
          });
        }
      } else {
        setState(() => _elapsed++);
      }
    });
  }

  Future<void> _choose(Map<String, dynamic> q, String option) async {
    final id = _qid(q);
    if (id.isEmpty) return;
    setState(() {
      _answers[id] = option;
      _pending[id] = option;
    });
    await _writeSnapshot();
    unawaited(_flushAnswers());
  }

  Future<void> _writeSnapshot() async {
    if (_sessionId.isEmpty) return;
    Map<String, dynamic> previous = {};
    final raw = _prefs?.getString(_snapshotKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) previous = Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    previous['answers'] = _answers;
    previous['flaggedQuestions'] = _flaggedQuestionIds.toList();
    await _prefs?.setString(_snapshotKey, jsonEncode(previous));
  }

  Future<void> _flushAnswers() async {
    if (_saving || _pending.isEmpty || _sessionId.isEmpty) return;
    _saving = true;
    try {
      while (_pending.isNotEmpty) {
        final batch = Map<String, String>.from(_pending);
        _pending.clear();
        try {
          await ref.read(examRepositoryProvider).saveAnswers(
            _sessionId,
            batch.entries
                .map((e) => {'questionId': e.key, 'selectedAnswer': e.value})
                .toList(),
          );
        } catch (_) {
          // Chỉ khôi phục các câu chưa bị người dùng chọn lại mới hơn trong lúc request đang chạy.
          for (final entry in batch.entries) {
            _pending.putIfAbsent(entry.key, () => entry.value);
          }
          if (mounted) {
            AppFeedback.toast(
              context,
              'Chưa đồng bộ được câu trả lời. Bản nháp vẫn được lưu trên máy.',
              type: FeedbackType.warning,
            );
          }
          break;
        }
      }
    } finally {
      _saving = false;
    }
  }

  Future<bool> _confirmLeave() async {
    // Nếu chưa tạo được phiên thi trên server (đang tải hoặc lỗi khởi tạo), cho phép thoát thẳng.
    if (_sessionId.isEmpty || _error != null) {
      return true;
    }
    final leave = await AppFeedback.confirm(
      context,
      title: 'Rời khỏi bài thi',
      message:
          'Rời phòng thi sẽ hủy phiên làm bài hiện tại và xóa bản nháp. Bạn có chắc muốn tiếp tục?',
      confirmLabel: 'Rời khỏi',
      destructive: true,
    );
    if (leave == true) {
      try {
        await ref.read(examRepositoryProvider).cancel(_sessionId);
      } catch (e) {
        if (mounted) {
          AppFeedback.toast(
            context,
            parseApiError(e, fallback: 'Không thể hủy phiên thi lúc này.'),
            type: FeedbackType.error,
          );
        }
        return false;
      }
      await _prefs?.remove(_snapshotKey);
      return true;
    }
    return false;
  }

  Future<void> _submit({bool auto = false}) async {
    if (_submitting) return;
    if (!auto) {
      final yes = await AppFeedback.confirm(
        context,
        title: 'Nộp bài thi',
        message: 'Bạn đã trả lời $_answered/$_total câu. Xác nhận nộp bài?',
        confirmLabel: 'Nộp bài',
      );
      if (yes != true) return;
    }
    setState(() => _submitting = true);
    try {
      await _flushAnswers();
      var snapshot = <String, dynamic>{};
      final raw = _prefs?.getString(_snapshotKey);
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) snapshot = Map<String, dynamic>.from(decoded);
        } catch (_) {}
      }
      final key = (snapshot['submissionKey'] ?? const Uuid().v4()).toString();
      snapshot['submissionKey'] = key;
      await _prefs?.setString(_snapshotKey, jsonEncode(snapshot));

      final answerPayload = _answers.entries
          .map((e) => {'questionId': e.key, 'selectedAnswer': e.value})
          .toList();

      final result = await ref.read(examRepositoryProvider).submit({
        'sessionId': _sessionId,
        'submissionKey': key,
        'testId': widget.testId,
        if (widget.partNumbers != null &&
            widget.partNumbers!.isNotEmpty &&
            widget.assignmentId == null &&
            widget.sourceResultId == null)
          'partNumbers': widget.partNumbers,
        if (widget.assignmentId != null) 'assignmentId': widget.assignmentId,
        if (widget.sourceResultId != null)
          'sourceResultId': widget.sourceResultId,
        if (widget.sourceResultId != null) 'questionIds': widget.questionIds,
        'totalTime': _elapsed,
        'answers': answerPayload,
      });

      final resultId = (result['testResultId'] ?? '').toString();
      if (resultId.isEmpty) {
        throw const FormatException('Phản hồi nộp bài thiếu testResultId.');
      }
      await _prefs?.remove(_snapshotKey);
      _clock?.cancel();
      if (mounted) {
        context.go(
          '/results/$resultId?testId=${Uri.encodeComponent(widget.testId)}',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        AppFeedback.toast(
          context,
          parseApiError(e, fallback: 'Nộp bài chưa thành công.'),
          type: FeedbackType.error,
        );
      }
    }
  }

  Future<void> _toggleAudio(String url) async {
    try {
      if (_playingUrl != url) {
        await _audio.setUrl(url);
        _playingUrl = url;
        await _audio.setSpeed(_speed);
        await _audio.play();
      } else if (_audioPlaying) {
        await _audio.pause();
      } else {
        await _audio.setSpeed(_speed);
        await _audio.play();
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Không phát được tệp âm thanh.',
          type: FeedbackType.error,
        );
      }
    }
  }

  Future<void> _restartAudio(String url) async {
    try {
      if (_playingUrl != url) {
        await _audio.setUrl(url);
        _playingUrl = url;
      } else {
        await _audio.seek(Duration.zero);
      }
      await _audio.setSpeed(_speed);
      await _audio.play();
    } catch (_) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Không tải lại được tệp âm thanh.',
          type: FeedbackType.error,
        );
      }
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _playerStateSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.partNumbers != null && widget.partNumbers!.length == 1
        ? 'Luyện tập Part ${widget.partNumbers!.first}'
        : 'Phòng thi TOEIC';

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _allowPop) return;
        final leave = await _confirmLeave();
        if (leave && context.mounted) {
          setState(() => _allowPop = true);
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(title),
          leading: IconButton(
            tooltip: 'Thoát phòng thi',
            onPressed: () async {
              if (await _confirmLeave() && context.mounted) {
                context.go('/courses/${widget.testId}');
              }
            },
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _stateError()
              : _questionsBody(),
        ),
      ),
    );
  }

  Widget _stateError() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _initialize();
              },
              child: const Text('Thử lại'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _questionsBody() {
    final activeContexts = _contexts
        .where((c) => c['partNumber'] == _activePart)
        .toList();

    return Column(
      children: [
        _summaryBar(),
        if (_availableParts.length > 1)
          SizedBox(
            height: 48,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              children: [
                for (final p in _availableParts)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('Part $p'),
                      selected: _activePart == p,
                      onSelected: (_) => setState(() => _activePart = p),
                    ),
                  ),
              ],
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                for (final ctx in activeContexts) _contextGroupCard(ctx),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _openPalette,
                      icon: const Icon(Icons.grid_view),
                      label: const Text('Câu hỏi'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: _submitting ? null : () => _submit(),
                      child: Text(_submitting ? 'Đang nộp...' : 'Nộp bài thi'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _summaryBar() => Container(
    decoration: BoxDecoration(
      image: DecorationImage(
        image: const AssetImage(AppAssets.examHeaderBg),
        fit: BoxFit.cover,
        colorFilter: ColorFilter.mode(
          Colors.white.withValues(alpha: .88),
          BlendMode.srcOver,
        ),
      ),
      border: const Border(bottom: BorderSide(color: EditorialColors.lineLight)),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            '${_exam['titleTest'] ?? 'TOEIC'}\nĐã làm: $_answered / $_total câu',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          _formatClock(_isCountdown ? _remaining : _elapsed),
          style: const TextStyle(
            color: EditorialColors.accent,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            fontFeatures: EditorialTypography.tabularFigures,
          ),
        ),
      ],
    ),
  );

  String _formatClock(int value) {
    final safe = value < 0 ? 0 : value;
    final h = safe ~/ 3600;
    final m = (safe ~/ 60) % 60;
    final s = safe % 60;
    return h > 0
        ? '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
        : '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// Hiển thị một cụm `ContextQuestion` (audio, ảnh, đoạn văn hiển thị 1 lần) kèm các câu hỏi con.
  Widget _contextGroupCard(Map<String, dynamic> ctx) {
    final part = (ctx['partNumber'] as num?)?.toInt() ?? 1;
    final audio = (ctx['audioUrl'] ?? '').toString().trim();
    final image = (ctx['imageUrl'] ?? '').toString().trim();
    final paragraph = (ctx['paragraph'] ?? '').toString().trim();
    final childQuestions = (ctx['questions'] as List? ?? const [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      elevation: 0,
      color: EditorialColors.surface,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: EditorialColors.line),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (audio.isNotEmpty) _audioControls(audio),
            if (image.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: Image.network(
                    image,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Container(
                      padding: const EdgeInsets.all(16),
                      color: EditorialColors.secondary,
                      child: const Row(
                        children: [
                          Icon(
                            Icons.broken_image_outlined,
                            color: EditorialColors.muted,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Không tải được hình ảnh câu hỏi.',
                              style: TextStyle(color: EditorialColors.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (paragraph.isNotEmpty) _paragraphBlock(part, paragraph),
            for (var i = 0; i < childQuestions.length; i++) ...[
              if (i > 0) const Divider(height: 24),
              _questionBlock(childQuestions[i], part),
            ],
          ],
        ),
      ),
    );
  }

  /// Với Part 7, tách các đoạn đọc ghép theo delimiter chuẩn `--- BÀI ĐỌC 2 ---` và `--- BÀI ĐỌC 3 ---`.
  Widget _paragraphBlock(int part, String paragraph) {
    if (part != 7) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: EditorialColors.secondary,
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(
          paragraph,
          style: const TextStyle(fontSize: 15, height: 1.55),
        ),
      );
    }

    final passages = _splitPart7Passages(paragraph);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < passages.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EditorialColors.secondary,
              border: Border.all(color: EditorialColors.lineLight),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (passages.length > 1) ...[
                  Text(
                    'Bài đọc ${i + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: EditorialColors.accent,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  passages[i],
                  style: const TextStyle(fontSize: 15, height: 1.55),
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<String> _splitPart7Passages(String raw) {
    final parts = raw
        .split(RegExp(r'\s*---\s*BÀI ĐỌC\s*[23]\s*---\s*'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return parts.isEmpty ? [raw] : parts;
  }

  Widget _questionBlock(Map<String, dynamic> q, int part) {
    final id = _qid(q);
    final num = q['questionNumber'] ?? '';
    final selected = _answers[id];
    final prompt = (q['questionContent'] ?? '').toString().trim();
    final options = part == 2 ? const ['A', 'B', 'C'] : const ['A', 'B', 'C', 'D'];

    return Column(
      key: _questionKeys[id],
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Câu $num',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: EditorialColors.accent,
                fontFeatures: EditorialTypography.tabularFigures,
              ),
            ),
            if (part == 1)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Text(
                  'Chọn hình phù hợp nhất',
                  style: TextStyle(fontSize: 12, color: EditorialColors.muted),
                ),
              ),
            const Spacer(),
            if (id.isNotEmpty)
              IconButton(
                tooltip: 'Đánh dấu câu',
                onPressed: () {
                  setState(() {
                    if (!_flaggedQuestionIds.add(id)) {
                      _flaggedQuestionIds.remove(id);
                    }
                  });
                  unawaited(_writeSnapshot());
                },
                icon: Icon(
                  _flaggedQuestionIds.contains(id)
                      ? Icons.flag
                      : Icons.outlined_flag,
                  color: _flaggedQuestionIds.contains(id)
                      ? EditorialColors.warning
                      : EditorialColors.muted,
                ),
              ),
          ],
        ),
        if (part >= 3 && prompt.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              prompt,
              style: const TextStyle(fontSize: 16, height: 1.5),
            ),
          ),
        for (final opt in options) _answerTile(q, id, part, opt, selected),
      ],
    );
  }

  Widget _answerTile(
    Map<String, dynamic> q,
    String id,
    int part,
    String option,
    String? selected,
  ) {
    // Part 1 và Part 2 theo chuẩn TOEIC chỉ hiển thị nhãn chữ cái (A/B/C/D hoặc A/B/C), không hiển thị nội dung text.
    final optionText = part <= 2
        ? ''
        : (q['option$option'] ?? '').toString().trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected == option ? EditorialColors.accentSoft : Colors.white,
        child: InkWell(
          onTap: () => _choose(q, option),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                border: Border.all(
                  color: selected == option
                      ? EditorialColors.accent
                      : EditorialColors.line,
                ),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Row(
                children: [
                  Text(
                    '($option)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: selected == option
                          ? EditorialColors.accent
                          : EditorialColors.primary,
                    ),
                  ),
                  if (optionText.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    Expanded(child: Text(optionText)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _audioControls(String url) {
    final isCurrent = _playingUrl == url;
    final totalMs = isCurrent ? _audioDuration.inMilliseconds : 0;
    final posMs = isCurrent
        ? _audioPosition.inMilliseconds.clamp(0, totalMs > 0 ? totalMs : 0)
        : 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: EditorialColors.secondary,
        border: Border.all(color: EditorialColors.lineLight),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  tooltip: isCurrent && _audioPlaying ? 'Tạm dừng' : 'Phát',
                  onPressed: () => _toggleAudio(url),
                  icon: Icon(
                    isCurrent && _audioPlaying
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled,
                    color: EditorialColors.accent,
                    size: 32,
                  ),
                ),
              ),
              Expanded(
                child: Slider(
                  value: totalMs > 0 ? posMs.toDouble() : 0,
                  max: totalMs > 0 ? totalMs.toDouble() : 1,
                  onChanged: isCurrent && totalMs > 0
                      ? (v) => _audio.seek(Duration(milliseconds: v.round()))
                      : null,
                ),
              ),
              Text(
                isCurrent
                    ? '${_formatClock(_audioPosition.inSeconds)}/${_formatClock(_audioDuration.inSeconds)}'
                    : '00:00',
                style: const TextStyle(
                  fontSize: 12,
                  fontFeatures: EditorialTypography.tabularFigures,
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () => _restartAudio(url),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Tải lại'),
              ),
              const SizedBox(width: 8),
              const Text('Tốc độ:', style: TextStyle(fontSize: 13)),
              const SizedBox(width: 6),
              DropdownButton<double>(
                value: _speed,
                isDense: true,
                items: [
                  for (double speed = .5; speed <= 2.001; speed += .25)
                    DropdownMenuItem(
                      value: speed,
                      child: Text(
                        '${speed.toStringAsFixed(speed % 1 == 0 ? 1 : 2)}×',
                      ),
                    ),
                ],
                onChanged: (speed) async {
                  if (speed != null) {
                    setState(() => _speed = speed);
                    await _audio.setSpeed(speed);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openPalette() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * .72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Bảng câu hỏi · $_answered/$_total câu',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.3,
                ),
                itemCount: _questions.length,
                itemBuilder: (context, index) {
                  final q = _questions[index];
                  final id = _qid(q);
                  final partNum = (q['partNumber'] as num?)?.toInt() ?? 1;
                  final answered = _answers[id]?.isNotEmpty == true;
                  return SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        if (_activePart != partNum) {
                          setState(() => _activePart = partNum);
                        }
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          final targetContext = _questionKeys[id]?.currentContext;
                          if (targetContext != null && targetContext.mounted) {
                            Scrollable.ensureVisible(
                              targetContext,
                              duration: const Duration(milliseconds: 350),
                              curve: Curves.easeInOut,
                            );
                          }
                        });
                      },
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: _flaggedQuestionIds.contains(id)
                            ? const Color(0xFFFFF3CD)
                            : answered
                            ? EditorialColors.accentSoft
                            : Colors.white,
                      ),
                      child: Text(
                        '${q['questionNumber'] ?? index + 1}',
                        style: const TextStyle(
                          fontFeatures: EditorialTypography.tabularFigures,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    ),
  );
}
