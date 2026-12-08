import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/theme/editorial_typography.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../ai/presentation/ai_assistant_sheet.dart';
import '../data/results_repository.dart';

/// Màn hình Xem lại kết quả bài thi:
/// - Hiển thị điểm ước tính TOEIC (Nghe/Đọc) hoặc số câu đúng, nhận xét giáo viên và nhãn nộp trễ.
/// - Bộ lọc nhanh (Tất cả, Câu sai/Bỏ trống, Part 1..7) và bảng điều hướng câu hỏi có highlight 1.8 giây.
/// - Hiển thị đầy đủ đáp án A–D, audio, ảnh, đoạn văn, transcript, bản dịch, giải thích và Trợ lý AI Nuna.
class TestResultScreen extends ConsumerStatefulWidget {
  const TestResultScreen({
    super.key,
    required this.resultId,
    this.testId,
    this.assignmentView = false,
  });

  final String resultId;
  final String? testId;
  final bool assignmentView;

  @override
  ConsumerState<TestResultScreen> createState() => _TestResultScreenState();
}

class _TestResultScreenState extends ConsumerState<TestResultScreen> {
  Map<String, dynamic>? _result;
  bool _loading = true;
  Object? _error;

  String _filterMode = 'ALL'; // ALL | WRONG
  int? _filterPart;
  int? _highlightedIndex;
  Timer? _highlightTimer;

  final Map<int, GlobalKey> _keys = {};
  final AudioPlayer _audio = AudioPlayer();
  String? _playingUrl;
  bool _audioPlaying = false;
  StreamSubscription<PlayerState>? _playerSub;

  @override
  void initState() {
    super.initState();
    _playerSub = _audio.playerStateStream.listen((state) {
      if (!mounted) return;
      final playing =
          state.playing && state.processingState != ProcessingState.completed;
      if (_audioPlaying != playing) setState(() => _audioPlaying = playing);
    });
    _load();
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _playerSub?.cancel();
    _audio.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _result = await ref
          .read(resultsRepositoryProvider)
          .getResult(widget.resultId);
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> get _questions {
    final raw = _result?['questions'];
    if (raw is List) {
      return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    return const [];
  }

  String? get _resolvedTestId {
    final fromResult = _result?['testId']?.toString().trim();
    if (fromResult != null && fromResult.isNotEmpty) return fromResult;
    return widget.testId;
  }

  List<String> get _wrongQuestionIds => _questions
      .where((q) => q['isCorrect'] != true)
      .map((q) => (q['questionId'] ?? q['id'] ?? '').toString())
      .where((id) => id.isNotEmpty)
      .toList();

  Future<void> _toggleAudio(String url) async {
    try {
      if (_playingUrl != url) {
        await _audio.setUrl(url);
        _playingUrl = url;
        await _audio.play();
      } else if (_audioPlaying) {
        await _audio.pause();
      } else {
        await _audio.play();
      }
    } catch (_) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Không phát được tệp âm thanh.',
          type: FeedbackType.error,
        );
      }
    }
  }

  void _jumpToQuestion(int index) {
    final targetQuestion = _questions[index];
    final isCorrect = targetQuestion['isCorrect'] == true;
    final part = (targetQuestion['partNumber'] as num?)?.toInt();

    // Nếu câu mục tiêu đang bị ẩn bởi bộ lọc hiện tại, tự động nới lỏng bộ lọc trước khi cuộn tới.
    if ((_filterMode == 'WRONG' && isCorrect) ||
        (_filterPart != null && _filterPart != part)) {
      setState(() {
        if (_filterMode == 'WRONG' && isCorrect) _filterMode = 'ALL';
        if (_filterPart != null && _filterPart != part) _filterPart = null;
      });
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[index]?.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOut,
        );
      }
      _highlightTimer?.cancel();
      if (mounted) setState(() => _highlightedIndex = index);
      _highlightTimer = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) setState(() => _highlightedIndex = null);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final backTarget = _resolvedTestId == null
        ? '/courses'
        : '/courses/$_resolvedTestId';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kết quả bài thi'),
        leading: IconButton(
          tooltip: 'Quay lại',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(backTarget);
            }
          },
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      floatingActionButton: NunaFloatingButton(
        heroTag: 'nuna_result_fab',
        tooltip: 'Hỏi Trợ lý Nuna về kết quả',
        onPressed: () => showAiAssistantSheet(
          context,
          resultId: widget.resultId,
          pageContext: 'test-result',
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: _loading
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(
                      height: 420,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                )
              : _error != null
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 420,
                      child: ErrorView(
                        message: parseApiError(
                          _error!,
                          fallback: 'Không tải được kết quả bài thi.',
                        ),
                        onRetry: _load,
                      ),
                    ),
                  ],
                )
              : _content(),
        ),
      ),
    );
  }

  /// Thẻ "NHẬN XÉT TỪ NUNA" chọn linh vật Toby theo tỷ lệ câu đúng và hỗ trợ nhảy tới câu sai đầu tiên.
  Widget _nunaResultCommentCard(
    List<Map<String, dynamic>> questions,
    Map<String, dynamic> result,
  ) {
    final total = (result['totalQuestions'] as num?)?.toInt() ?? questions.length;
    final correctCount = (result['correctCount'] as num?)?.toInt() ??
        questions.where((q) => q['isCorrect'] == true).length;
    final ratio = total > 0 ? correctCount / total : 0.0;
    final firstWrongIndex = questions.indexWhere((q) => q['isCorrect'] != true);
    final wrongCount = _wrongQuestionIds.length;

    final mascotAsset = ratio >= 0.8
        ? AppAssets.tobyWinningTrophy
        : ratio >= 0.5
        ? AppAssets.tobyCompletion
        : AppAssets.tobyEncouragement;

    final headline = ratio >= 0.8
        ? 'Xuất sắc! Bạn đã nắm rất chắc bài này.'
        : ratio >= 0.5
        ? 'Khá tốt! Hãy xem lại các câu chưa đúng nhé.'
        : 'Bạn đã hoàn thành bài thi. Còn $wrongCount câu cần xem lại.';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EditorialColors.surface,
        border: Border.all(color: EditorialColors.lineLight),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Image.asset(
                mascotAsset,
                width: 60,
                height: 60,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'NHẬN XÉT TỪ NUNA',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: EditorialColors.accent,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      headline,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: EditorialColors.primary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (firstWrongIndex >= 0)
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () => _jumpToQuestion(firstWrongIndex),
                    child: Text(
                      'Chữa câu sai đầu tiên (#${questions[firstWrongIndex]['questionNumber'] ?? firstWrongIndex + 1})',
                    ),
                  ),
                ),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: () => showAiAssistantSheet(
                    context,
                    resultId: widget.resultId,
                    pageContext: 'test-result',
                  ),
                  child: const Text('Phân tích cùng Nuna'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _content() {
    final r = _result ?? {};
    final scoreType = (r['scoreType'] ?? '').toString();
    final isScaled = scoreType == 'ESTIMATED_SCALED';
    final score = r['score'];
    final questions = _questions;
    final totalQuestions = r['totalQuestions'] ?? questions.length;
    final testId = _resolvedTestId;
    final teacherComment = (r['teacherComment'] ?? '').toString().trim();
    final isLate = r['assignmentLate'] == true;

    for (var i = 0; i < questions.length; i++) {
      _keys.putIfAbsent(i, GlobalKey.new);
    }

    final availableParts =
        questions
            .map((q) => (q['partNumber'] as num?)?.toInt())
            .whereType<int>()
            .toSet()
            .toList()
          ..sort();

    final filteredIndices = <int>[];
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      if (_filterMode == 'WRONG' && q['isCorrect'] == true) continue;
      if (_filterPart != null &&
          (q['partNumber'] as num?)?.toInt() != _filterPart) {
        continue;
      }
      filteredIndices.add(i);
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: EditorialColors.secondary,
              border: Border.all(color: EditorialColors.line),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Column(
              children: [
                Text(
                  isScaled ? 'ĐIỂM ƯỚC TÍNH' : 'SỐ CÂU ĐÚNG',
                  style: const TextStyle(
                    color: EditorialColors.muted,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  score == null ? '—' : score.toString(),
                  style: const TextStyle(
                    fontSize: 44,
                    fontWeight: FontWeight.bold,
                    color: EditorialColors.accent,
                    fontFeatures: EditorialTypography.tabularFigures,
                  ),
                ),
                Text(
                  isScaled
                      ? 'Thang điểm 10–990 · Tổng $totalQuestions câu'
                      : 'Số câu đúng · Tổng $totalQuestions câu',
                  style: const TextStyle(color: EditorialColors.muted),
                ),
                if (isLate) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      border: Border.all(color: EditorialColors.warning),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: const Text(
                      'Nộp trễ hạn',
                      style: TextStyle(
                        color: EditorialColors.warning,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 24,
                  runSpacing: 12,
                  children: [
                    _metric('Nghe', r['listeningScore']),
                    _metric('Đọc', r['readingScore']),
                    _metric(
                      'Đúng',
                      '${r['correctCount'] ?? '—'} / $totalQuestions',
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (teacherComment.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: EditorialColors.accentSoft,
                border: Border.all(color: EditorialColors.accent),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Nhận xét của giáo viên',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: EditorialColors.accent,
                        ),
                      ),
                      if (r['commentedAt'] != null)
                        Text(
                          DateTimeUtils.formatDateTime(r['commentedAt']),
                          style: const TextStyle(
                            fontSize: 12,
                            color: EditorialColors.muted,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(teacherComment, style: const TextStyle(height: 1.45)),
                ],
              ),
            ),
          ],
          if (testId != null && !widget.assignmentView) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _wrongQuestionIds.isEmpty
                        ? null
                        : () => context.push(
                            '/courses/$testId/take?sourceResultId=${Uri.encodeComponent(widget.resultId)}&questionIds=${Uri.encodeComponent(_wrongQuestionIds.join(','))}',
                          ),
                    icon: const Icon(Icons.replay),
                    label: Text(
                      'Luyện lại câu sai (${_wrongQuestionIds.length})',
                    ),
                  ),
                ),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () => context.push(
                      '/courses/$testId/take?mode=fulltest&duration=120',
                    ),
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Làm lại toàn bộ đề'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          _nunaResultCommentCard(questions, r),
          const SizedBox(height: 16),
          if (questions.isNotEmpty) ...[
            _palette(questions),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text('Tất cả (${questions.length})'),
                    selected: _filterMode == 'ALL',
                    onSelected: (_) => setState(() => _filterMode = 'ALL'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(
                      'Câu sai / Bỏ trống (${_wrongQuestionIds.length})',
                    ),
                    selected: _filterMode == 'WRONG',
                    onSelected: (_) => setState(() => _filterMode = 'WRONG'),
                  ),
                  const SizedBox(width: 8),
                  for (final part in availableParts)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('Part $part'),
                        selected: _filterPart == part,
                        onSelected: (selected) => setState(
                          () => _filterPart = selected ? part : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (filteredIndices.isEmpty)
              const EmptyView(message: 'Không có câu hỏi nào khớp bộ lọc.')
            else
              for (final idx in filteredIndices)
                _questionResult(idx, questions[idx]),
          ] else
            const EmptyView(
              message: 'Chi tiết câu hỏi chưa có trong phản hồi.',
            ),
        ],
      ),
    );
  }

  Widget _metric(String label, dynamic value) => Column(
    children: [
      Text(label, style: const TextStyle(color: EditorialColors.muted)),
      const SizedBox(height: 4),
      Text(
        value?.toString() ?? '—',
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          fontFeatures: EditorialTypography.tabularFigures,
        ),
      ),
    ],
  );

  Widget _palette(List<Map<String, dynamic>> questions) => Card(
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(3),
      side: const BorderSide(color: EditorialColors.line),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Đi tới câu hỏi',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: questions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final q = questions[index];
                final correct = q['isCorrect'] == true;
                return SizedBox(
                  width: 52,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => _jumpToQuestion(index),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: correct
                          ? const Color(0xFFEAF7EF)
                          : const Color(0xFFFFEEEE),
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
        ],
      ),
    ),
  );

  Widget _questionResult(int index, Map<String, dynamic> q) {
    final correct = q['isCorrect'] == true;
    final selected = (q['selectedAnswer'] ?? '').toString().trim();
    final answer = (q['correctAnswer'] ?? '').toString().trim();
    final explanation = (q['explanation'] ?? '').toString().trim();
    final transcript = (q['transcript'] ?? '').toString().trim();
    final translation = (q['translation'] ?? '').toString().trim();
    final paragraph = (q['paragraph'] ?? '').toString().trim();
    final imageUrl = (q['imageUrl'] ?? '').toString().trim();
    final audioUrl = (q['audioUrl'] ?? '').toString().trim();
    final content = (q['questionContent'] ?? '').toString().trim();
    final partNum = (q['partNumber'] as num?)?.toInt();
    final isHighlighted = _highlightedIndex == index;

    final options = [
      for (final key in const ['A', 'B', 'C', 'D'])
        if ((q['option$key'] ?? '').toString().trim().isNotEmpty ||
            answer == key ||
            selected == key)
          (key, (q['option$key'] ?? '').toString().trim()),
    ];

    return AnimatedContainer(
      key: _keys[index],
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isHighlighted ? EditorialColors.accentSoft : Colors.white,
        border: Border.all(
          color: isHighlighted ? EditorialColors.accent : EditorialColors.line,
          width: isHighlighted ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Câu ${q['questionNumber'] ?? index + 1}${partNum == null ? '' : ' · Part $partNum'}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Hỏi Nuna về câu này',
                  onPressed: () => showAiAssistantSheet(
                    context,
                    resultId: widget.resultId,
                    questionId: (q['questionId'] ?? q['id'])?.toString(),
                    questionNumber: int.tryParse(
                      '${q['questionNumber'] ?? index + 1}',
                    ),
                    pageContext: 'test-result',
                  ),
                  icon: const NunaAvatar(
                    size: 28,
                    assetPath: AppAssets.tobyMainCheering,
                    showOnlineDot: false,
                  ),
                ),
                Icon(
                  correct ? Icons.check_circle : Icons.cancel,
                  color: correct ? EditorialColors.success : EditorialColors.danger,
                ),
              ],
            ),
            if (audioUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 8),
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () => _toggleAudio(audioUrl),
                    icon: Icon(
                      _playingUrl == audioUrl && _audioPlaying
                          ? Icons.pause
                          : Icons.volume_up_outlined,
                    ),
                    label: Text(
                      _playingUrl == audioUrl && _audioPlaying
                          ? 'Tạm dừng audio'
                          : 'Nghe lại audio',
                    ),
                  ),
                ),
              ),
            if (imageUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Text(
                    'Không tải được ảnh câu hỏi.',
                    style: TextStyle(color: EditorialColors.muted),
                  ),
                ),
              ),
            if (paragraph.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                color: EditorialColors.secondary,
                child: Text(paragraph, style: const TextStyle(height: 1.5)),
              ),
            if (content.isNotEmpty) ...[
              Text(content, style: const TextStyle(fontSize: 15, height: 1.5)),
              const SizedBox(height: 8),
            ],
            if (options.isNotEmpty) ...[
              for (final opt in options)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: opt.$1 == answer
                        ? const Color(0xFFEAF7EF)
                        : opt.$1 == selected && !correct
                        ? const Color(0xFFFFEEEE)
                        : Colors.white,
                    border: Border.all(
                      color: opt.$1 == answer
                          ? EditorialColors.success
                          : opt.$1 == selected && !correct
                          ? EditorialColors.danger
                          : EditorialColors.lineLight,
                    ),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Row(
                    children: [
                      Text(
                        '(${opt.$1})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (opt.$2.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Expanded(child: Text(opt.$2)),
                      ] else
                        const Spacer(),
                      if (opt.$1 == answer)
                        const Text(
                          'ĐÁP ÁN ĐÚNG',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: EditorialColors.success,
                          ),
                        )
                      else if (opt.$1 == selected)
                        const Text(
                          'BẠN CHỌN',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: EditorialColors.danger,
                          ),
                        ),
                    ],
                  ),
                ),
            ] else ...[
              Text(
                'Bạn chọn: ${selected.isEmpty ? 'Bỏ trống' : selected}',
              ),
              if (answer.isNotEmpty)
                Text(
                  'Đáp án đúng: $answer',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: EditorialColors.accent,
                  ),
                ),
            ],
            if (explanation.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Giải thích: $explanation',
                  style: const TextStyle(height: 1.45),
                ),
              ),
            if (transcript.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Transcript: $transcript',
                  style: const TextStyle(
                    color: EditorialColors.muted,
                    height: 1.45,
                  ),
                ),
              ),
            if (translation.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Bản dịch: $translation',
                  style: const TextStyle(
                    color: EditorialColors.muted,
                    height: 1.45,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
