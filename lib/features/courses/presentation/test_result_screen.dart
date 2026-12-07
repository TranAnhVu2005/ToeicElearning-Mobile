import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../ai/presentation/ai_assistant_sheet.dart';
import '../../auth/application/auth_controller.dart';

class TestResultScreen extends ConsumerStatefulWidget {
  const TestResultScreen({super.key, required this.resultId, this.testId});
  final String resultId;
  final String? testId;
  @override
  ConsumerState<TestResultScreen> createState() => _TestResultScreenState();
}

class _TestResultScreenState extends ConsumerState<TestResultScreen> {
  Map<String, dynamic>? _result;
  bool _loading = true;
  Object? _error;
  final Map<int, GlobalKey> _keys = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _result = await ref
          .read(authRepositoryProvider)
          .examResult(widget.resultId);
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> get _questions {
    final raw =
        _result?['questions'] ??
        _result?['questionResults'] ??
        _result?['details'] ??
        _result?['answers'];
    return raw is List
        ? raw.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : [];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Kết quả bài thi'),
      leading: IconButton(
        tooltip: 'Quay lại',
        onPressed: () => context.go(
          '/courses${widget.testId == null ? '' : '/${widget.testId}'}',
        ),
        icon: const Icon(Icons.arrow_back),
      ),
    ),
    floatingActionButton: FloatingActionButton(
      heroTag: 'nuna_result_fab',
      tooltip: 'Hỏi Trợ lý Nuna về kết quả',
      onPressed: () => showAiAssistantSheet(
        context,
        resultId: widget.resultId,
        pageContext: 'test-result',
      ),
      child: const Icon(Icons.smart_toy_outlined),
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
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Không tải được kết quả.'),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _load,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : _content(),
      ),
    ),
  );

  Widget _content() {
    final r = _result ?? {};
    final scoreType = (r['scoreType'] ?? '').toString();
    final score = r['score'];
    final questions = _questions;
    for (var i = 0; i < questions.length; i++) {
      _keys.putIfAbsent(i, GlobalKey.new);
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: EditorialColors.secondary,
            border: Border.all(color: EditorialColors.line),
          ),
          child: Column(
            children: [
              Text(
                scoreType == 'ESTIMATED_SCALED'
                    ? 'ĐIỂM ƯỚC TÍNH'
                    : 'SỐ CÂU ĐÚNG',
                style: const TextStyle(
                  color: EditorialColors.muted,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                score == null ? '—' : score.toString(),
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.bold,
                  color: EditorialColors.accent,
                ),
              ),
              Text(
                scoreType == 'ESTIMATED_SCALED'
                    ? 'Thang điểm 10–990'
                    : 'RAW_CORRECT_COUNT · ${r['totalQuestions'] ?? questions.length} câu',
              ),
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
                    '${r['correctCount'] ?? '—'} / ${r['totalQuestions'] ?? questions.length}',
                  ),
                ],
              ),
            ],
          ),
        ),
        if (widget.testId != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                onPressed: () => context.push(
                  '/exam/take/${widget.testId}?sourceResultId=${Uri.encodeComponent(widget.resultId)}',
                ),
                icon: const Icon(Icons.replay),
                label: const Text('Luyện lại các câu sai'),
              ),
            ),
          ),
        const SizedBox(height: 16),
        if (questions.isNotEmpty) _palette(questions),
        const SizedBox(height: 12),
        for (var i = 0; i < questions.length; i++)
          _questionResult(i, questions[i]),
        if (questions.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Chi tiết câu hỏi chưa có trong phản hồi.',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  Widget _metric(String label, dynamic value) => Column(
    children: [
      Text(label, style: const TextStyle(color: EditorialColors.muted)),
      const SizedBox(height: 4),
      Text(
        value?.toString() ?? '—',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    ],
  );

  Widget _palette(List<Map<String, dynamic>> questions) => Card(
    elevation: 0,
    shape: RoundedRectangleBorder(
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
            height: 56,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: questions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final q = questions[index];
                final correct = q['isCorrect'] == true || q['correct'] == true;
                return SizedBox(
                  width: 52,
                  child: OutlinedButton(
                    onPressed: () => Scrollable.ensureVisible(
                      _keys[index]!.currentContext!,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeInOut,
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: correct
                          ? const Color(0xFFEAF7EF)
                          : const Color(0xFFFFEEEE),
                    ),
                    child: Text(
                      '${q['questionNumber'] ?? q['number'] ?? index + 1}',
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
    final correct = q['isCorrect'] == true || q['correct'] == true;
    final selected =
        q['selectedAnswer'] ?? q['userAnswer'] ?? q['yourAnswer'] ?? 'Bỏ trống';
    final answer = q['correctAnswer'] ?? q['answer'];
    final explanation = q['explanation'] ?? q['explain'];
    final transcript = q['transcript'] ?? q['audioTranscript'];
    return Card(
      key: _keys[index],
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: EditorialColors.line),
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
                    'Câu ${q['questionNumber'] ?? q['number'] ?? index + 1}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'Hỏi Nuna về câu này',
                  onPressed: () => showAiAssistantSheet(
                    context,
                    resultId: widget.resultId,
                    questionId: (q['questionId'] ?? q['id'])?.toString(),
                    questionNumber: int.tryParse(
                      '${q['questionNumber'] ?? q['number'] ?? index + 1}',
                    ),
                    pageContext: 'test-result',
                  ),
                  icon: const Icon(
                    Icons.smart_toy_outlined,
                    color: EditorialColors.accent,
                  ),
                ),
                Icon(
                  correct ? Icons.check_circle : Icons.cancel,
                  color: correct ? Colors.green : Colors.red,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              (q['questionText'] ?? q['content'] ?? q['question'] ?? '')
                  .toString(),
            ),
            const SizedBox(height: 8),
            Text('Bạn chọn: $selected'),
            if (answer != null)
              Text(
                'Đáp án đúng: $answer',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: EditorialColors.accent,
                ),
              ),
            if (explanation != null && explanation.toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Giải thích: $explanation'),
              ),
            if (transcript != null && transcript.toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Transcript: $transcript',
                  style: const TextStyle(color: EditorialColors.muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
