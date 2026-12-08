import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/theme/editorial_typography.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';
import '../data/dictation_repository.dart';

/// Lớp bảo vệ route Dictation: yêu cầu đăng nhập trước khi gọi `GET /api/exam/{testId}/dictation`.
class DictationAuthGuard extends ConsumerWidget {
  const DictationAuthGuard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (auth.isLoading) {
      return const Scaffold(
        body: SafeArea(child: Center(child: CircularProgressIndicator())),
      );
    }
    if (auth.valueOrNull == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/login');
      });
      return const Scaffold(
        body: SafeArea(
          child: Center(child: Text('Đang chuyển đến đăng nhập…')),
        ),
      );
    }
    return child;
  }
}

/// Màn hình Nghe chép chính tả (Dictation) cho Part 1–4:
/// - Phát audio với tốc độ 0.5×–2.0×, thanh kéo tiến độ, tua ±3 giây và lặp đoạn.
/// - Chia transcript theo từng vế câu (bảo vệ tên viết tắt và ký hiệu người nói `W-Am:`, `M-Br:`, ...).
/// - So sánh theo từng vế bằng LCS, ẩn kết quả khi chạm/gõ vào ô nhập liệu, hỗ trợ bỏ qua vế,
///   hiện đáp án vế/toàn bộ, xem bản dịch và lưu nháp cục bộ trên thiết bị.
class DictationTakeScreen extends ConsumerStatefulWidget {
  const DictationTakeScreen({
    super.key,
    required this.testId,
    this.partNumbers,
    this.initialSpeed,
  });

  final String testId;
  final List<int>? partNumbers;
  final double? initialSpeed;

  @override
  ConsumerState<DictationTakeScreen> createState() =>
      _DictationTakeScreenState();
}

class _DictationTakeScreenState extends ConsumerState<DictationTakeScreen> {
  final AudioPlayer _player = AudioPlayer();
  final TextEditingController _answer = TextEditingController();
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  List<Map<String, dynamic>> _items = [];
  final Map<int, Map<int, String>> _draftAnswers = {};
  final Map<int, int> _draftPositions = {};
  SharedPreferences? _prefs;

  int _itemIndex = 0;
  int _clauseIndex = 0;
  late double _speed;
  bool _loading = true;
  bool _loop = false;
  bool _checked = false;
  bool _revealClause = false;
  bool _revealFull = false;
  bool _showTranslation = false;
  Object? _error;

  String get _draftKey => 'dictation_draft_${widget.testId}';
  Map<String, dynamic> get _item => _items.isEmpty ? {} : _items[_itemIndex];
  String get _transcript => (_item['transcript'] ?? '').toString();
  String get _translation => (_item['translation'] ?? '').toString().trim();
  List<String> get _clauses => splitDictationClauses(_transcript);
  int get _safeClauseIndex =>
      _clauses.isEmpty ? 0 : _clauseIndex.clamp(0, _clauses.length - 1);
  String get _clause => _clauses.isEmpty ? '' : _clauses[_safeClauseIndex];
  String get _audioUrl => (_item['audioUrl'] ?? '').toString().trim();

  @override
  void initState() {
    super.initState();
    const validSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
    _speed = validSpeeds.contains(widget.initialSpeed)
        ? widget.initialSpeed!
        : 1.0;
    _posSub = _player.positionStream.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _durSub = _player.durationStream.listen((d) {
      if (mounted && d != null) setState(() => _duration = d);
    });
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _prefs = await SharedPreferences.getInstance();
      final data = await ref
          .read(dictationRepositoryProvider)
          .getDictation(widget.testId);
      _items = _parseDictationContexts(data);
      if (_items.isEmpty) {
        throw const FormatException(
          'Đề thi chưa có nội dung nghe chép chính tả cho lựa chọn này.',
        );
      }
      _restoreDraft();
      if (_audioUrl.isNotEmpty) {
        unawaited(_setAudio(_audioUrl));
      }
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  /// Trích xuất danh sách context Listening từ `DictationResponseDTO.contexts`.
  List<Map<String, dynamic>> _parseDictationContexts(
    Map<String, dynamic> root,
  ) {
    final rawContexts = root['contexts'];
    if (rawContexts is! List) return const [];
    final selectedParts = widget.partNumbers?.toSet();

    return rawContexts
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .where((ctx) {
          final part = (ctx['partNumber'] as num?)?.toInt();
          final transcript = (ctx['transcript'] ?? '').toString().trim();
          if (transcript.isEmpty) return false;
          if (part != null && (part < 1 || part > 4)) return false;
          if (selectedParts != null &&
              part != null &&
              !selectedParts.contains(part)) {
            return false;
          }
          return true;
        })
        .toList();
  }

  void _restoreDraft() {
    final raw = _prefs?.getString(_draftKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final saved = jsonDecode(raw);
      if (saved is! Map) return;
      final itemDrafts = saved['items'];
      if (itemDrafts is Map) {
        for (final entry in itemDrafts.entries) {
          final item = int.tryParse(entry.key.toString());
          if (item == null || entry.value is! Map) continue;
          final draft = Map<String, dynamic>.from(entry.value as Map);
          _draftPositions[item] = (draft['clauseIndex'] as num?)?.toInt() ?? 0;
          final clauses = draft['answers'];
          if (clauses is Map) {
            _draftAnswers[item] = {
              for (final answer in clauses.entries)
                if (int.tryParse(answer.key.toString()) != null)
                  int.parse(answer.key.toString()): answer.value.toString(),
            };
          }
        }
      }
      _itemIndex = ((saved['itemIndex'] as num?)?.toInt() ?? 0).clamp(
        0,
        _items.length - 1,
      );
      final rawClause =
          _draftPositions[_itemIndex] ??
          (saved['clauseIndex'] as num?)?.toInt() ??
          0;
      _clauseIndex = _clauses.isEmpty
          ? 0
          : rawClause.clamp(0, _clauses.length - 1);
      final itemDraft = _draftAnswers[_itemIndex] ?? {};
      _answer.text = itemDraft[_clauseIndex] ?? '';
    } catch (_) {
      // Bỏ qua bản nháp bị lỗi định dạng JSON để không làm hỏng màn hình.
    }
  }

  Future<void> _saveDraft() async {
    _draftAnswers.putIfAbsent(_itemIndex, () => {})[_safeClauseIndex] =
        _answer.text;
    _draftPositions[_itemIndex] = _safeClauseIndex;
    await _prefs?.setString(
      _draftKey,
      jsonEncode({
        'itemIndex': _itemIndex,
        'items': {
          for (final entry in _draftAnswers.entries)
            '${entry.key}': {
              'clauseIndex': _draftPositions[entry.key] ?? 0,
              'answers': {
                for (final answer in entry.value.entries)
                  '${answer.key}': answer.value,
              },
            },
        },
      }),
    );
  }

  void _onTextChanged(String _) {
    if (_checked) {
      setState(() => _checked = false);
    } else {
      setState(() {});
    }
    unawaited(_saveDraft());
  }

  void _check() => setState(() => _checked = true);

  Future<void> _skipClause() async {
    await _saveDraft();
    if (_safeClauseIndex + 1 < _clauses.length) {
      setState(() {
        _clauseIndex = _safeClauseIndex + 1;
        _answer.text = _draftAnswers[_itemIndex]?[_clauseIndex] ?? '';
        _checked = false;
        _revealClause = false;
      });
    } else if (_itemIndex + 1 < _items.length) {
      await _selectItem(_itemIndex + 1);
    } else {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Bạn đã hoàn thành toàn bộ các đoạn nghe trong lựa chọn này.',
          type: FeedbackType.success,
        );
      }
      return;
    }
    await _saveDraft();
  }

  Future<void> _selectItem(int index) async {
    await _saveDraft();
    setState(() {
      _itemIndex = index;
      final restored = _draftPositions[index] ?? 0;
      _clauseIndex = _clauses.isEmpty
          ? 0
          : restored.clamp(0, _clauses.length - 1);
      _answer.text = _draftAnswers[index]?[_clauseIndex] ?? '';
      _checked = false;
      _revealClause = false;
      _revealFull = false;
      _showTranslation = false;
    });
    await _saveDraft();
    if (_audioUrl.isNotEmpty) await _setAudio(_audioUrl);
  }

  Future<void> _setAudio(String url) async {
    try {
      await _player.setUrl(url);
      await _player.setSpeed(_speed);
    } catch (_) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Không tải được tệp âm thanh.',
          type: FeedbackType.error,
        );
      }
    }
  }

  Future<void> _toggleAudio() async {
    if (_audioUrl.isEmpty) return;
    try {
      if (_player.audioSource == null) await _setAudio(_audioUrl);
      if (_player.playing) {
        await _player.pause();
      } else {
        await _player.play();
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

  Future<void> _seek(int seconds) async {
    final position = _player.position + Duration(seconds: seconds);
    final duration = _player.duration ?? position;
    await _player.seek(
      position < Duration.zero
          ? Duration.zero
          : position > duration
          ? duration
          : position,
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _answer.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: true,
    appBar: AppBar(title: const Text('Nghe chép chính tả')),
    body: SafeArea(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ErrorView(
                  message: parseApiError(
                    _error!,
                    fallback: 'Không tải được nội dung dictation.',
                  ),
                  onRetry: _load,
                ),
              ),
            )
          : _items.isEmpty
          ? const EmptyView(message: 'Đề thi chưa có nội dung dictation.')
          : _body(),
    ),
  );

  Widget _body() => Column(
    children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) => SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => _selectItem(index),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: index == _itemIndex
                          ? EditorialColors.accentSoft
                          : Colors.white,
                    ),
                    child: Text(
                      'Đoạn ${index + 1} (P${_items[index]['partNumber'] ?? '?'})',
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Đoạn ${_itemIndex + 1}/${_items.length} · Part ${_item['partNumber'] ?? '—'}',
              style: const TextStyle(
                color: EditorialColors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Nghe audio và nhập lại chính xác từng vế câu bạn nghe được.',
              style: TextStyle(fontSize: 15, color: EditorialColors.muted),
            ),
            const SizedBox(height: 16),
            Text(
              'Vế ${_clauses.isEmpty ? 0 : _safeClauseIndex + 1} / ${_clauses.length}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: EditorialTypography.tabularFigures,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _answer,
              onTap: () {
                if (_checked) setState(() => _checked = false);
              },
              onChanged: _onTextChanged,
              minLines: 3,
              maxLines: 6,
              textInputAction: TextInputAction.newline,
              decoration: const InputDecoration(
                labelText: 'Nhập lại những gì bạn nghe được (Tiếng Anh)',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Số từ đã gõ: ${_answer.text.trim().isEmpty ? 0 : _answer.text.trim().split(RegExp(r'\s+')).length}',
              style: const TextStyle(color: EditorialColors.muted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  label: const Text('Hiện đáp án vế này'),
                  selected: _revealClause,
                  onSelected: (v) => setState(() => _revealClause = v),
                ),
                FilterChip(
                  label: const Text('Hiện toàn bộ transcript'),
                  selected: _revealFull,
                  onSelected: (v) => setState(() => _revealFull = v),
                ),
                if (_translation.isNotEmpty)
                  FilterChip(
                    label: const Text('Bản dịch'),
                    selected: _showTranslation,
                    onSelected: (v) => setState(() => _showTranslation = v),
                  ),
              ],
            ),
            if (_checked || _revealClause)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _resultView(),
              ),
            if (_revealFull)
              Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: EditorialColors.surface,
                  border: Border.all(color: EditorialColors.line),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Toàn bộ Transcript',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: EditorialColors.accent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(_transcript, style: const TextStyle(height: 1.5)),
                  ],
                ),
              ),
            if (_showTranslation && _translation.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: EditorialColors.accentSoft,
                  border: Border.all(color: EditorialColors.lineLight),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bản dịch tham khảo',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: EditorialColors.accent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(_translation, style: const TextStyle(height: 1.5)),
                  ],
                ),
              ),
          ],
        ),
      ),
      _audioControlBar(),
    ],
  );

  Widget _audioControlBar() {
    final totalMs = _duration.inMilliseconds;
    final posMs = _position.inMilliseconds.clamp(0, totalMs > 0 ? totalMs : 0);

    return Material(
      elevation: 5,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: totalMs > 0 ? posMs.toDouble() : 0,
                    max: totalMs > 0 ? totalMs.toDouble() : 1,
                    onChanged: totalMs > 0
                        ? (v) => _player.seek(Duration(milliseconds: v.round()))
                        : null,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    '${_formatDuration(_position)}/${_formatDuration(_duration)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontFeatures: EditorialTypography.tabularFigures,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                IconButton(
                  tooltip: 'Lùi 3 giây',
                  onPressed: () => _seek(-3),
                  icon: const Icon(Icons.replay_5),
                ),
                StreamBuilder<PlayerState>(
                  stream: _player.playerStateStream,
                  builder: (context, state) => FilledButton.icon(
                    onPressed: _toggleAudio,
                    icon: Icon(
                      state.data?.playing == true
                          ? Icons.pause
                          : Icons.play_arrow,
                    ),
                    label: Text(state.data?.playing == true ? 'Dừng' : 'Phát'),
                  ),
                ),
                IconButton(
                  tooltip: 'Tiến 3 giây',
                  onPressed: () => _seek(3),
                  icon: const Icon(Icons.forward_5),
                ),
                IconButton(
                  tooltip: 'Lặp đoạn',
                  onPressed: () async {
                    setState(() => _loop = !_loop);
                    await _player.setLoopMode(
                      _loop ? LoopMode.one : LoopMode.off,
                    );
                  },
                  icon: Icon(
                    Icons.repeat,
                    color: _loop ? EditorialColors.accent : null,
                  ),
                ),
                const Spacer(),
                DropdownButton<double>(
                  value: _speed,
                  items: [
                    for (final speed in [.5, .75, 1.0, 1.25, 1.5, 1.75, 2.0])
                      DropdownMenuItem(value: speed, child: Text('$speed×')),
                  ],
                  onChanged: (speed) async {
                    if (speed != null) {
                      setState(() => _speed = speed);
                      await _player.setSpeed(speed);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: TextButton.icon(
                      onPressed: _skipClause,
                      icon: const Icon(Icons.skip_next),
                      label: const Text('Bỏ qua vế'),
                    ),
                  ),
                ),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: _check,
                      icon: const Icon(Icons.check),
                      label: const Text('Kiểm tra kết quả'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultView() {
    final target = _clause
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    final typed = _answer.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    final matched = suffixLcsMatches(target, typed);
    final visibleCount = _revealClause
        ? target.length
        : typed.length.clamp(0, target.length);

    final isFullMatch =
        target.isNotEmpty && matched.length == target.length && typed.length == target.length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EditorialColors.secondary,
        border: Border.all(color: EditorialColors.line),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.asset(
                isFullMatch
                    ? AppAssets.tobyCompletion
                    : AppAssets.tobyEncouragement,
                width: 34,
                height: 34,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isFullMatch
                      ? 'Chính xác hoàn toàn! Tiếp tục phát huy nhé.'
                      : 'Gần đúng rồi — hãy xem các từ gợi ý màu xanh bên dưới.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isFullMatch
                        ? EditorialColors.success
                        : EditorialColors.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 5,
            runSpacing: 6,
            children: [
              for (var i = 0; i < target.length; i++)
                Text(
                  i >= visibleCount
                      ? '*****'
                      : (matched.contains(i) || _revealClause)
                      ? target[i]
                      : '*****',
                  style: TextStyle(
                    color: matched.contains(i)
                        ? Colors.green.shade700
                        : i < visibleCount
                        ? EditorialColors.danger
                        : EditorialColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tách transcript thành các vế câu theo dấu câu kết thúc, bảo vệ tên viết tắt và nhãn người nói TOEIC.
List<String> splitDictationClauses(String transcript) {
  const dotMarker = '\uE000';
  const colonMarker = '\uE001';
  var protected = transcript;
  const abbreviations = [
    r'Mr\.',
    r'Mrs\.',
    r'Ms\.',
    r'Dr\.',
    r'St\.',
    r'Jr\.',
    r'Sr\.',
    r'vs\.',
    r'etc\.',
    r'U\.S\.',
    r'a\.m\.',
    r'p\.m\.',
  ];
  for (final abbreviation in abbreviations) {
    protected = protected.replaceAllMapped(
      RegExp(abbreviation, caseSensitive: false),
      (match) => match.group(0)!.replaceAll('.', dotMarker),
    );
  }
  protected = protected.replaceAllMapped(
    RegExp(r'\b[MW]-(?:Am|Br|Au|Cn):', caseSensitive: false),
    (match) => match.group(0)!.replaceAll(':', colonMarker),
  );
  return protected
      .split(RegExp(r'(?<=[.,;:?!])\s+'))
      .map(
        (part) =>
            part.replaceAll(dotMarker, '.').replaceAll(colonMarker, ':').trim(),
      )
      .where((part) => part.isNotEmpty)
      .toList();
}

/// Tìm tập chỉ số các từ khớp theo thuật toán Quy hoạch động LCS.
Set<int> suffixLcsMatches(List<String> expected, List<String> typed) {
  final a = expected.map(normalizeDictationWord).toList();
  final b = typed.map(normalizeDictationWord).toList();
  final dp = List.generate(
    a.length + 1,
    (_) => List<int>.filled(b.length + 1, 0),
  );
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      dp[i][j] = a[i - 1].isNotEmpty && a[i - 1] == b[j - 1]
          ? dp[i - 1][j - 1] + 1
          : (dp[i - 1][j] > dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1]);
    }
  }
  final matched = <int>{};
  var i = a.length;
  var j = b.length;
  while (i > 0 && j > 0) {
    if (a[i - 1].isNotEmpty && a[i - 1] == b[j - 1]) {
      matched.add(i - 1);
      i--;
      j--;
    } else if (dp[i - 1][j] >= dp[i][j - 1]) {
      i--;
    } else {
      j--;
    }
  }
  return matched;
}

String normalizeDictationWord(String word) =>
    word.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
