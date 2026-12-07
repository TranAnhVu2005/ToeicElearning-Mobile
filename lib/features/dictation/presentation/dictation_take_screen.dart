// ignore_for_file: curly_braces_in_flow_control_structures

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';
import '../data/dictation_repository.dart';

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

class DictationTakeScreen extends ConsumerStatefulWidget {
  const DictationTakeScreen({
    super.key,
    required this.testId,
    this.partNumbers,
  });
  final String testId;
  final List<int>? partNumbers;
  @override
  ConsumerState<DictationTakeScreen> createState() =>
      _DictationTakeScreenState();
}

class _DictationTakeScreenState extends ConsumerState<DictationTakeScreen> {
  final AudioPlayer _player = AudioPlayer();
  final TextEditingController _answer = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  final Map<int, Map<int, String>> _draftAnswers = {};
  final Map<int, int> _draftPositions = {};
  SharedPreferences? _prefs;
  int _itemIndex = 0, _clauseIndex = 0;
  double _speed = 1;
  bool _loading = true, _loop = false, _checked = false;
  Object? _error;

  String get _draftKey => 'dictation_draft_${widget.testId}';
  Map<String, dynamic> get _item => _items.isEmpty ? {} : _items[_itemIndex];
  String get _transcript => (_item['transcript'] ?? '').toString();
  List<String> get _clauses => splitDictationClauses(_transcript);
  String get _clause => _clauses.isEmpty
      ? ''
      : _clauses[_clauseIndex.clamp(0, _clauses.length - 1).toInt()];
  String get _audioUrl =>
      (_item['audioUrl'] ?? _item['audio'] ?? _item['audioLink'] ?? '')
          .toString();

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
      _prefs = await SharedPreferences.getInstance();
      final data = await ref.read(dictationRepositoryProvider).getDictation(widget.testId);
      _items = _flattenDictation(data);
      if (_items.isEmpty)
        throw const FormatException(
          'Đề thi chưa có nội dung nghe chép chính tả.',
        );
      _restoreDraft();
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> _flattenDictation(Map<String, dynamic> root) {
    final found = <Map<String, dynamic>>[];
    void walk(dynamic value, {int? inheritedPart, String? inheritedAudio}) {
      if (value is List) {
        for (final child in value) {
          walk(
            child,
            inheritedPart: inheritedPart,
            inheritedAudio: inheritedAudio,
          );
        }
      } else if (value is Map) {
        final map = Map<String, dynamic>.from(value);
        final part =
            int.tryParse(
              '${map['partNumber'] ?? map['partId'] ?? inheritedPart ?? ''}',
            ) ??
            inheritedPart;
        final audio =
            (map['audioUrl'] ??
                    map['audioLink'] ??
                    map['audio'] ??
                    inheritedAudio)
                ?.toString();
        final transcript = map['transcript']?.toString();
        if (transcript != null && transcript.trim().isNotEmpty) {
          found.add({...map, 'partNumber': part, 'audioUrl': audio});
          return;
        }
        for (final entry in map.entries) {
          if (entry.value is Map || entry.value is List) {
            walk(entry.value, inheritedPart: part, inheritedAudio: audio);
          }
        }
      }
    }

    walk(root);
    final unique = <String, Map<String, dynamic>>{};
    for (final row in found) {
      final key =
          '${row['questionId'] ?? row['id'] ?? row['questionNumber'] ?? unique.length}:${row['transcript']}';
      unique.putIfAbsent(key, () => row);
    }
    return unique.values.where((row) {
      final part = int.tryParse('${row['partNumber'] ?? ''}');
      return (part == null || (part >= 1 && part <= 4)) &&
          (widget.partNumbers == null ||
              part == null ||
              widget.partNumbers!.contains(part));
    }).toList();
  }

  void _restoreDraft() {
    final raw = _prefs?.getString(_draftKey);
    if (raw == null) return;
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
    _itemIndex =
        (saved['itemIndex'] as num?)
            ?.toInt()
            .clamp(0, _items.length - 1)
            .toInt() ??
        0;
    final itemDraft = _draftAnswers[_itemIndex] ?? {};
    _clauseIndex =
        _draftPositions[_itemIndex] ??
        (saved['clauseIndex'] as num?)?.toInt() ??
        0;
    _answer.text = itemDraft[_clauseIndex] ?? (saved['text'] ?? '').toString();
  }

  Future<void> _saveDraft() async {
    _draftAnswers.putIfAbsent(_itemIndex, () => {})[_clauseIndex] =
        _answer.text;
    _draftPositions[_itemIndex] = _clauseIndex;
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
    setState(() => _checked = false);
    unawaited(_saveDraft());
  }

  void _check() => setState(() => _checked = true);

  Future<void> _skipClause() async {
    await _saveDraft();
    if (_clauseIndex + 1 < _clauses.length) {
      setState(() {
        _clauseIndex++;
        _answer.clear();
        _checked = false;
      });
    } else if (_itemIndex + 1 < _items.length) {
      await _selectItem(_itemIndex + 1);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Bạn đã hoàn thành các câu dictation trong lựa chọn này.',
            ),
          ),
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
      _clauseIndex = _draftPositions[index] ?? 0;
      _answer.text = _draftAnswers[index]?[_clauseIndex] ?? '';
      _checked = false;
    });
    await _saveDraft();
    if (_audioUrl.isNotEmpty) await _setAudio(_audioUrl);
  }

  Future<void> _setAudio(String url) async {
    try {
      await _player.setUrl(url);
      await _player.setSpeed(_speed);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Không tải được audio: $e')));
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
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Không phát được audio: $e')));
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

  @override
  void dispose() {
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
                  message: 'Không tải được nội dung dictation.',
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
                      '${_items[index]['questionNumber'] ?? index + 1}',
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Câu ${_item['questionNumber'] ?? _item['number'] ?? _itemIndex + 1} · Part ${_item['partNumber'] ?? '—'}',
              style: const TextStyle(
                color: EditorialColors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              (_item['contextText'] ??
                      _item['content'] ??
                      _item['questionText'] ??
                      'Nghe audio và nhập lại câu bạn nghe được.')
                  .toString(),
              style: const TextStyle(fontSize: 18, height: 1.5),
            ),
            const SizedBox(height: 20),
            Text(
              'Vế ${_clauseIndex + 1} / ${_clauses.length}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _answer,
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
            if (_checked)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: _resultView(),
              ),
          ],
        ),
      ),
      _audioControlBar(),
    ],
  );

  Widget _audioControlBar() => Material(
    elevation: 5,
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Lùi 3 giây',
                onPressed: () => _seek(-3),
                icon: const Icon(Icons.remove_circle_outline),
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
                icon: const Icon(Icons.add_circle_outline),
              ),
              IconButton(
                tooltip: 'Lặp',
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
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: _skipClause,
                  icon: const Icon(Icons.skip_next),
                  label: const Text('Bỏ qua vế'),
                ),
              ),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _check,
                  icon: const Icon(Icons.check),
                  label: const Text('Kiểm tra'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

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
    final visible = typed.length.clamp(0, target.length);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EditorialColors.secondary,
        border: Border.all(color: EditorialColors.line),
      ),
      child: Wrap(
        spacing: 5,
        runSpacing: 6,
        children: [
          for (var i = 0; i < target.length; i++)
            Text(
              i >= visible
                  ? '*****'
                  : matched.contains(i)
                  ? target[i]
                  : (i < typed.length ? typed[i] : '*****'),
              style: TextStyle(
                color: i >= visible
                    ? EditorialColors.muted
                    : matched.contains(i)
                    ? Colors.green.shade700
                    : Colors.red.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

List<String> splitDictationClauses(String transcript) {
  const dotMarker = '\uE000';
  const colonMarker = '\uE001';
  var protected = transcript;
  final abbreviations = [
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
    RegExp(r'W-Am:', caseSensitive: false),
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
  var i = a.length, j = b.length;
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
