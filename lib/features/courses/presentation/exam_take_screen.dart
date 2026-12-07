// ignore_for_file: curly_braces_in_flow_control_structures

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../ai/presentation/ai_assistant_sheet.dart';
import '../../auth/application/auth_controller.dart';

class ExamTakeScreen extends ConsumerStatefulWidget {
  const ExamTakeScreen({
    super.key,
    required this.testId,
    this.part,
    this.sourceResultId,
    this.assignmentId,
  });
  final String testId;
  final int? part;
  final String? sourceResultId;
  final String? assignmentId;
  @override
  ConsumerState<ExamTakeScreen> createState() => _ExamTakeScreenState();
}

class _ExamTakeScreenState extends ConsumerState<ExamTakeScreen> {
  Map<String, dynamic> _session = {};
  Map<String, dynamic> _exam = {};
  List<Map<String, dynamic>> _questions = [];
  final Map<String, String> _answers = {};
  final Map<String, String> _pending = {};
  final Map<String, GlobalKey> _questionKeys = {};
  final AudioPlayer _audio = AudioPlayer();
  SharedPreferences? _prefs;
  Timer? _clock;
  int _remaining = 0;
  int _elapsed = 0;
  double _speed = 1;
  String? _error;
  String? _playingUrl;
  bool _loading = true, _saving = false, _submitting = false, _allowPop = false;

  String get _sessionId => (_session['sessionId'] ?? '').toString();
  String get _snapshotKey => 'exam_draft_$_sessionId';
  int get _total => _questions.length;
  int get _answered => _answers.values.where((v) => v.isNotEmpty).length;

  @override
  void initState() {
    super.initState();
    unawaited(stopAiAssistantMedia());
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final repository = ref.read(authRepositoryProvider);
      _session = await repository.startExamSession(
        testId: widget.testId,
        mode: widget.part == null ? 'FULL' : 'PRACTICE',
        partNumbers: widget.part == null ? null : [widget.part!],
        sourceResultId: widget.sourceResultId,
        assignmentId: widget.assignmentId,
        durationLimitMinutes: widget.part == null ? 120 : null,
      );
      final rawExam = widget.part == null
          ? await repository.examDetails(widget.testId)
          : await repository.examPart(widget.testId, widget.part!);
      _exam = rawExam;
      _questions = _extractQuestions(rawExam);
      if (_questions.isEmpty)
        throw const FormatException('Đề thi chưa có dữ liệu câu hỏi.');
      for (final q in _questions) {
        final id = _qid(q);
        if (id.isNotEmpty) _questionKeys[id] = GlobalKey();
      }
      final serverAnswers = _session['savedAnswers'];
      if (serverAnswers is List) {
        for (final item in serverAnswers.whereType<Map>()) {
          final id = (item['questionId'] ?? '').toString();
          final answer = (item['selectedAnswer'] ?? '').toString();
          if (id.isNotEmpty && answer.isNotEmpty) _answers[id] = answer;
        }
      }
      final saved = _prefs!.getString(_snapshotKey);
      if (saved != null) {
        final snapshot = jsonDecode(saved);
        if (snapshot is Map && snapshot['answers'] is Map) {
          for (final entry in (snapshot['answers'] as Map).entries) {
            _answers[entry.key.toString()] = entry.value.toString();
          }
        }
      }
      _remaining =
          (_session['remainingSeconds'] as num?)?.toInt() ??
          (widget.part == null ? 7200 : 0);
      _elapsed = (_session['elapsedSeconds'] as num?)?.toInt() ?? 0;
      _startClock();
      if (mounted)
        setState(() {
          _loading = false;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          _error = e.toString();
          _loading = false;
        });
    }
  }

  List<Map<String, dynamic>> _extractQuestions(dynamic value) {
    if (value is List)
      return value.whereType<Map>().map(Map<String, dynamic>.from).toList();
    if (value is Map) {
      for (final key in [
        'questions',
        'questionList',
        'questionDTOs',
        'items',
        'content',
      ]) {
        final nested = value[key];
        if (nested is List)
          return nested
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
      }
      for (final key in ['data', 'part', 'exam', 'test', 'result']) {
        final nested = value[key];
        final found = _extractQuestions(nested);
        if (found.isNotEmpty) return found;
      }
      for (final item in value.values) {
        if (item is List) {
          final found = _extractQuestions(item);
          if (found.isNotEmpty) return found;
        }
      }
    }
    return [];
  }

  String _qid(Map<String, dynamic> q) =>
      (q['questionId'] ?? q['id'] ?? q['questionID'] ?? '').toString();
  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remaining == 1) {
        timer.cancel();
        setState(() => _remaining = 0);
        _submit(auto: true);
      } else if (_remaining > 1 && mounted) {
        setState(() => _remaining--);
      } else if (mounted) {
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
    final raw = _prefs?.getString(_snapshotKey);
    final previous = raw == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(raw) as Map);
    previous['answers'] = _answers;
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
          await ref
              .read(authRepositoryProvider)
              .saveExamAnswers(
                _sessionId,
                batch.entries
                    .map(
                      (e) => {'questionId': e.key, 'selectedAnswer': e.value},
                    )
                    .toList(),
              );
        } catch (_) {
          _pending.addAll(batch);
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Chưa đồng bộ được câu trả lời. Bản nháp vẫn lưu trên máy.',
                ),
              ),
            );
          break;
        }
      }
    } finally {
      _saving = false;
    }
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rời khỏi bài thi'),
        content: const Text(
          'Rời phòng thi sẽ hủy phiên làm bài hiện tại và xóa bản nháp. Bạn có chắc muốn tiếp tục?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Ở lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Rời khỏi'),
          ),
        ],
      ),
    );
    if (leave == true) {
      try {
        await _flushAnswers();
        await ref.read(authRepositoryProvider).cancelExamSession(_sessionId);
      } catch (_) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không thể hủy phiên thi lúc này.')),
          );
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
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Nộp bài thi'),
          content: Text(
            'Bạn đã trả lời $_answered/$_total câu. Xác nhận nộp bài?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Tiếp tục làm'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Nộp bài'),
            ),
          ],
        ),
      );
      if (yes != true) return;
    }
    setState(() => _submitting = true);
    try {
      await _flushAnswers();
      var snapshot = <String, dynamic>{};
      final raw = _prefs?.getString(_snapshotKey);
      if (raw != null)
        snapshot = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final key = (snapshot['submissionKey'] ?? const Uuid().v4()).toString();
      snapshot['submissionKey'] = key;
      await _prefs?.setString(_snapshotKey, jsonEncode(snapshot));
      final answerPayload = _answers.entries
          .map((e) => {'questionId': e.key, 'selectedAnswer': e.value})
          .toList();
      final result = await ref.read(authRepositoryProvider).submitExam({
        'sessionId': _sessionId,
        'submissionKey': key,
        'testId': widget.testId,
        if (widget.part != null) 'partNumbers': [widget.part],
        if (widget.sourceResultId != null)
          'sourceResultId': widget.sourceResultId,
        'answers': answerPayload,
      });
      final resultId = (result['resultId'] ?? result['id'] ?? '').toString();
      if (resultId.isEmpty)
        throw const FormatException('Phản hồi nộp bài thiếu resultId.');
      await _prefs?.remove(_snapshotKey);
      _clock?.cancel();
      if (mounted)
        context.go(
          '/exam/results/$resultId?testId=${Uri.encodeComponent(widget.testId)}',
        );
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Nộp bài chưa thành công: $e')));
      }
    }
  }

  Future<void> _playAudio(String url) async {
    try {
      if (_playingUrl != url) {
        await _audio.setUrl(url);
        _playingUrl = url;
      } else {
        await _audio.seek(Duration.zero);
      }
      await _audio.setSpeed(_speed);
      await _audio.play();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Không phát được audio: $e')));
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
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
        title: Text(
          widget.part == null
              ? 'Phòng thi TOEIC'
              : 'Luyện tập Part ${widget.part}',
        ),
        leading: IconButton(
          tooltip: 'Thoát phòng thi',
          onPressed: () async {
            if (await _confirmLeave() && context.mounted)
              context.go('/courses/${widget.testId}');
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

  Widget _stateError() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              setState(() {
                _loading = true;
                _error = null;
              });
              _initialize();
            },
            child: const Text('Thử lại'),
          ),
        ],
      ),
    ),
  );

  Widget _questionsBody() => Column(
    children: [
      _summaryBar(),
      Expanded(
        child: ListView.builder(
          itemCount: _questions.length,
          itemBuilder: (context, index) => _questionCard(index),
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openPalette,
                  icon: const Icon(Icons.grid_view),
                  label: const Text('Câu hỏi'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _submitting ? null : () => _submit(),
                  child: Text(_submitting ? 'Đang nộp...' : 'Nộp bài thi'),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _summaryBar() => Padding(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            '${_exam['titleTest'] ?? _exam['title'] ?? 'TOEIC'}\nĐã làm: $_answered / $_total câu',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          _formatClock(_remaining > 0 ? _remaining : _elapsed),
          style: const TextStyle(
            color: EditorialColors.accent,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );

  String _formatClock(int value) {
    final h = value ~/ 3600, m = value ~/ 60 % 60, s = value % 60;
    return h > 0
        ? '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
        : '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Widget _questionCard(int index) {
    final q = _questions[index];
    final id = _qid(q);
    final num = q['questionNumber'] ?? q['number'] ?? index + 1;
    final part =
        (q['partNumber'] ??
                q['part'] ??
                widget.part ??
                _partForNumber(int.tryParse('$num') ?? index + 1))
            .toString();
    final audio = (q['audioUrl'] ?? q['audio'] ?? q['mediaUrl'] ?? '')
        .toString();
    final selected = _answers[id];
    var prompt =
        (q['questionText'] ??
                q['questionContent'] ??
                q['content'] ??
                q['question'] ??
                '')
            .toString();
    if (part == '7')
      prompt = prompt
          .replaceAll('--- BÀI ĐỌC 2 ---', '\n\n--- BÀI ĐỌC 2 ---\n\n')
          .replaceAll('--- BÀI ĐỌC 3 ---', '\n\n--- BÀI ĐỌC 3 ---\n\n');
    final options = _options(q);
    return Card(
      key: _questionKeys[id],
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: EditorialColors.line),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Câu $num',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: EditorialColors.accent,
                  ),
                ),
                const Spacer(),
                if (id.isNotEmpty)
                  IconButton(
                    tooltip: 'Đánh dấu câu',
                    onPressed: () => setState(
                      () => q['_flagged'] = !(q['_flagged'] == true),
                    ),
                    icon: Icon(
                      q['_flagged'] == true ? Icons.flag : Icons.outlined_flag,
                    ),
                  ),
              ],
            ),
            if (audio.isNotEmpty) _audioControls(audio),
            if (q['imageUrl'] != null || q['image'] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Image.network(
                  '${q['imageUrl'] ?? q['image']}',
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            if (prompt.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  prompt,
                  style: const TextStyle(fontSize: 16, height: 1.5),
                ),
              ),
            for (final option in options) _answerTile(id, option, selected),
            if (options.isEmpty)
              const Text('Câu hỏi chưa có lựa chọn hiển thị.'),
          ],
        ),
      ),
    );
  }

  String _partForNumber(int n) => n <= 6
      ? '1'
      : n <= 31
      ? '2'
      : n <= 70
      ? '3'
      : n <= 100
      ? '4'
      : n <= 130
      ? '5'
      : n <= 146
      ? '6'
      : '7';
  List<String> _options(Map<String, dynamic> q) {
    final part = int.tryParse(
      '${q['partNumber'] ?? q['part'] ?? widget.part ?? 0}',
    );
    final raw = q['options'] ?? q['answers'] ?? q['choices'];
    if (raw is Map) {
      final keys = raw.keys.map((e) => e.toString()).toList()..sort();
      return part == 2 ? keys.where((key) => key != 'D').toList() : keys;
    }
    if (raw is List) {
      final options = raw
          .map(
            (e) => e is Map
                ? (e['key'] ?? e['label'] ?? e['option'] ?? '').toString()
                : e.toString(),
          )
          .where((e) => e.isNotEmpty)
          .toList();
      return part == 2 ? options.where((key) => key != 'D').toList() : options;
    }
    final answerKeys = ['A', 'B', 'C', 'D']
        .where(
          (key) => q.containsKey('answer$key') || q.containsKey('option$key'),
        )
        .toList();
    if (answerKeys.isNotEmpty)
      return part == 2
          ? answerKeys.where((key) => key != 'D').toList()
          : answerKeys;
    return ['A', 'B', 'C', if (part != 2) 'D'];
  }

  Widget _answerTile(String id, String option, String? selected) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: selected == option ? EditorialColors.accentSoft : Colors.white,
      child: InkWell(
        onTap: () =>
            _choose(_questions.firstWhere((q) => _qid(q) == id), option),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: Border.all(
                color: selected == option
                    ? EditorialColors.accent
                    : EditorialColors.line,
              ),
            ),
            child: Row(
              children: [
                Text(
                  option,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(_optionText(id, option))),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  String _optionText(String id, String key) {
    final q = _questions.firstWhere((q) => _qid(q) == id);
    final raw = q['options'] ?? q['answers'] ?? q['choices'];
    if (raw is Map) return (raw[key] ?? key).toString();
    if (raw is List) {
      final found = raw
          .whereType<Map>()
          .where(
            (e) => (e['key'] ?? e['label'] ?? e['option']).toString() == key,
          )
          .firstOrNull;
      return (found?['text'] ?? found?['content'] ?? found?['value'] ?? key)
          .toString();
    }
    return (q['answer$key'] ?? q['option$key'] ?? key).toString();
  }

  Widget _audioControls(String url) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      alignment: WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        IconButton(
          tooltip: 'Phát / tải lại audio',
          onPressed: () => _playAudio(url),
          icon: const Icon(Icons.refresh),
        ),
        const Text('Tốc độ'),
        DropdownButton<double>(
          value: _speed,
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
  );

  void _openPalette() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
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
                  final q = _questions[index], id = _qid(q);
                  final answered = _answers[id]?.isNotEmpty == true;
                  return SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Scrollable.ensureVisible(
                          _questionKeys[id]!.currentContext!,
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeInOut,
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: answered
                            ? EditorialColors.accentSoft
                            : Colors.white,
                      ),
                      child: Text(
                        '${q['questionNumber'] ?? q['number'] ?? index + 1}',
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
