import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';

/// Trình soạn thảo Đề thi TOEIC toàn màn hình (`Part -> ContextQuestion -> Question`):
/// - Dùng chung cho cả Admin (`/admin/tests/*`) và Giáo viên tạo đề riêng (`/classrooms/:id/tests/*`).
/// - Hỗ trợ 4 mẫu đề chuẩn cấu trúc cụm TOEIC (Full Test 200, Listening 100, Reading 100, Mini Test 50)
///   và bảng tra cứu Cấu trúc đề 7 Part.
/// - Tự động lưu nháp cục bộ (`SharedPreferences`), kiểm tra điều kiện xuất bản và tải media private.
class TestBuilderScreen extends ConsumerStatefulWidget {
  const TestBuilderScreen({super.key, this.classroomId, this.testId});
  final String? classroomId;
  final String? testId;

  @override
  ConsumerState<TestBuilderScreen> createState() => _TestBuilderScreenState();
}

class _TestBuilderScreenState extends ConsumerState<TestBuilderScreen> {
  final _title = TextEditingController();
  final _cover = TextEditingController();
  final _price = TextEditingController();
  final _scroll = ScrollController();

  List<Map<String, dynamic>> _parts = [];
  String _originalStatus = 'DRAFT';
  bool _loading = true;
  Object? _loadError;
  bool _saving = false;
  bool _vip = false;
  bool _dirty = false;
  Timer? _draftTimer;

  String get _draftKey =>
      'test_builder_${widget.classroomId ?? 'admin'}_${widget.testId ?? 'new'}';
  String get _base => widget.classroomId == null
      ? '/exam'
      : '/exam/classrooms/${widget.classroomId}/tests';

  static const _partDefaultStart = <int, int>{
    1: 1,
    2: 7,
    3: 32,
    4: 71,
    5: 101,
    6: 131,
    7: 147,
  };

  static const _partMaxQuestions = <int, int>{
    1: 6,
    2: 25,
    3: 39,
    4: 30,
    5: 30,
    6: 16,
    7: 54,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _cover.dispose();
    _price.dispose();
    _scroll.dispose();
    _draftTimer?.cancel();
    super.dispose();
  }

  Map<String, dynamic> _question(int number) => {
    'questionNumber': number,
    'questionContent': '',
    'optionA': '',
    'optionB': '',
    'optionC': '',
    'optionD': '',
    'correctAnswer': 'A',
    'explanation': '',
  };

  Map<String, dynamic> _contextGroup(
    List<int> questionNumbers, {
    String paragraph = '',
  }) => {
    'audioUrl': null,
    'imageUrl': null,
    'paragraph': paragraph,
    'transcript': '',
    'translation': '',
    'orderIndex': questionNumbers.first,
    'questions': [for (final n in questionNumbers) _question(n)],
  };

  Map<String, dynamic> _buildPartTemplate(
    int partNumber,
    List<int> groupSizes, {
    int? startAt,
  }) {
    var cursor = startAt ?? (_partDefaultStart[partNumber] ?? 1);
    final contexts = <Map<String, dynamic>>[];
    for (final size in groupSizes) {
      final nums = List<int>.generate(size, (_) => cursor++);
      var paragraph = '';
      if (partNumber == 7 && nums.first >= 176 && nums.first <= 185) {
        paragraph = 'Đoạn đọc 1...\n\n--- BÀI ĐỌC 2 ---\n\nĐoạn đọc 2...';
      } else if (partNumber == 7 && nums.first >= 186) {
        paragraph =
            'Đoạn đọc 1...\n\n--- BÀI ĐỌC 2 ---\n\nĐoạn đọc 2...\n\n--- BÀI ĐỌC 3 ---\n\nĐoạn đọc 3...';
      }
      contexts.add(_contextGroup(nums, paragraph: paragraph));
    }
    return {'partNumber': partNumber, 'contextQuestions': contexts};
  }

  List<Map<String, dynamic>> _template(String type) {
    final p1 = _buildPartTemplate(1, List.filled(6, 1), startAt: 1);
    final p2 = _buildPartTemplate(2, List.filled(25, 1), startAt: 7);
    final p3 = _buildPartTemplate(3, List.filled(13, 3), startAt: 32);
    final p4 = _buildPartTemplate(4, List.filled(10, 3), startAt: 71);
    final p5 = _buildPartTemplate(5, List.filled(30, 1), startAt: 101);
    final p6 = _buildPartTemplate(6, List.filled(4, 4), startAt: 131);
    final p7 = _buildPartTemplate(
      7,
      const [2, 2, 2, 3, 2, 3, 3, 4, 4, 4, 5, 5, 5, 5, 5],
      startAt: 147,
    );

    return switch (type) {
      'Full Test 200' => [p1, p2, p3, p4, p5, p6, p7],
      'Listening 100' => [p1, p2, p3, p4],
      'Reading 100' => [p5, p6, p7],
      'Mini Test 50' => [
        _buildPartTemplate(1, List.filled(6, 1), startAt: 1),
        _buildPartTemplate(2, List.filled(10, 1), startAt: 7),
        _buildPartTemplate(3, List.filled(4, 3), startAt: 32),
        _buildPartTemplate(4, List.filled(2, 3), startAt: 71),
        _buildPartTemplate(5, List.filled(16, 1), startAt: 101),
      ],
      _ => <Map<String, dynamic>>[],
    };
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      if (widget.testId != null) {
        final path = widget.classroomId == null
            ? '/exam/admin/${widget.testId}'
            : '$_base/${widget.testId}';
        final data = ApiClient.mapData(
          await ref.read(apiClientProvider).get(path),
        );
        _title.text = '${data['titleTest'] ?? ''}';
        _cover.text = '${data['coverImageUrl'] ?? ''}';
        _originalStatus = (data['status'] ?? 'DRAFT').toString().toUpperCase();
        _vip = data['isVip'] == true;
        _price.text = '${data['vipPriceVnd'] ?? ''}';
        _parts = _normalizeParts(
          data['parts'] ?? data['testParts'] ?? data['contextQuestions'],
        );
      } else {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_draftKey);
        if (raw != null && raw.isNotEmpty) {
          try {
            final saved = jsonDecode(raw);
            if (saved is Map<String, dynamic>) {
              _title.text = '${saved['titleTest'] ?? ''}';
              _cover.text = '${saved['coverImageUrl'] ?? ''}';
              _vip = saved['isVip'] == true;
              _price.text = '${saved['vipPriceVnd'] ?? ''}';
              _parts = _normalizeParts(saved['parts']);
              _dirty = true;
            }
          } catch (_) {
            // Bỏ qua bản nháp cục bộ nếu JSON bị lỗi.
          }
        }
      }
    } catch (e) {
      _loadError = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> _normalizeParts(dynamic raw) {
    if (raw is! List) return <Map<String, dynamic>>[];

    // Chỉ gộp theo partNumber khi dữ liệu đầu vào là danh sách phẳng `contextQuestions` từ API
    // (không chứa khóa `contextQuestions` lồng bên trong).
    final isFlatContextList =
        raw.isNotEmpty &&
        raw.first is Map &&
        (raw.first as Map).containsKey('partNumber') &&
        !(raw.first as Map).containsKey('contextQuestions');

    if (isFlatContextList) {
      final grouped = <int, List<Map<String, dynamic>>>{};
      for (final item in raw.whereType<Map>()) {
        final partNumber = (item['partNumber'] as num?)?.toInt() ?? 1;
        final ctx = Map<String, dynamic>.from(item)
          ..remove('partNumber')
          ..remove('id');
        final questions = ctx['questions'];
        ctx['questions'] = questions is List
            ? questions
                  .whereType<Map>()
                  .map((q) => Map<String, dynamic>.from(q)..remove('id'))
                  .toList()
            : <Map<String, dynamic>>[];
        grouped.putIfAbsent(partNumber, () => []).add(ctx);
      }
      return grouped.entries
          .map(
            (entry) => <String, dynamic>{
              'partNumber': entry.key,
              'contextQuestions': entry.value,
            },
          )
          .toList()
        ..sort(
          (a, b) => (a['partNumber'] as int).compareTo(b['partNumber'] as int),
        );
    }

    return raw.whereType<Map>().map((p) {
      final contexts = p['contextQuestions'] ?? p['contexts'] ?? p['questions'];
      final part = <String, dynamic>{
        'partNumber': (p['partNumber'] as num?)?.toInt() ?? 1,
        'contextQuestions': contexts is List
            ? contexts.whereType<Map>().map((c) {
                final q = c['questions'];
                return <String, dynamic>{
                  ...Map<String, dynamic>.from(c)..remove('id'),
                  'questions': q is List
                      ? q
                            .whereType<Map>()
                            .map(
                              (x) => Map<String, dynamic>.from(x)..remove('id'),
                            )
                            .toList()
                      : <Map<String, dynamic>>[],
                };
              }).toList()
            : <Map<String, dynamic>>[],
      };
      return part;
    }).toList();
  }

  Map<String, dynamic> _payload({required String status}) => {
    'titleTest': _title.text.trim(),
    'coverImageUrl': _cover.text.trim().isEmpty ? null : _cover.text.trim(),
    'clearCoverImage': _cover.text.trim().isEmpty,
    'status': status,
    'parts': _parts,
    if (widget.classroomId == null) ...{
      'isVip': _vip,
      'vipPriceVnd': _vip ? int.tryParse(_price.text.trim()) : null,
    },
  };

  List<String> _validatePublish() {
    final errors = <String>[];
    if (_parts.isEmpty) {
      errors.add('Đề thi chưa có Part nào.');
      return errors;
    }
    for (final part in _parts) {
      final pNum = (part['partNumber'] as num?)?.toInt() ?? 1;
      final contexts = (part['contextQuestions'] as List)
          .cast<Map<String, dynamic>>();
      if (contexts.isEmpty) {
        errors.add('Part $pNum chưa có cụm câu hỏi nào.');
        continue;
      }
      for (final ctx in contexts) {
        final questions = (ctx['questions'] as List)
            .cast<Map<String, dynamic>>();
        if (questions.isEmpty) {
          errors.add('Part $pNum có cụm câu hỏi chưa chứa câu nào.');
        }
        final paragraph = (ctx['paragraph'] ?? '').toString().trim();
        if ((pNum == 6 || pNum == 7) && paragraph.isEmpty) {
          errors.add(
            'Part $pNum cụm câu ${ctx['orderIndex'] ?? ''} thiếu đoạn văn.',
          );
        }
        if (pNum == 7 &&
            (paragraph.contains('--- BÀI ĐỌC 2 ---') ||
                paragraph.contains('--- BÀI ĐỌC 3 ---'))) {
          final sections = paragraph.split(RegExp(r'---\s*BÀI ĐỌC\s*[23]\s*---'));
          if (sections.any((s) => s.trim().isEmpty)) {
            errors.add(
              'Part 7 cụm câu ${ctx['orderIndex'] ?? ''} có đoạn đọc ghép bị để trống.',
            );
          }
        }
        for (final q in questions) {
          final qNum = q['questionNumber'] ?? '?';
          if (pNum >= 3 && pNum != 6) {
            if ((q['questionContent'] ?? '').toString().trim().isEmpty) {
              errors.add('Câu $qNum (Part $pNum) thiếu nội dung câu hỏi.');
            }
          }
          if (pNum >= 3) {
            for (final opt in ['A', 'B', 'C', 'D']) {
              if ((q['option$opt'] ?? '').toString().trim().isEmpty) {
                errors.add('Câu $qNum thiếu nội dung đáp án $opt.');
              }
            }
          }
        }
      }
    }
    return errors;
  }

  Future<void> _save({bool publish = false}) async {
    var titleText = _title.text.trim();
    if (titleText.isEmpty && !publish) {
      titleText = 'Đề thi chưa đặt tên';
      _title.text = titleText;
    } else if (titleText.isEmpty) {
      _showError('Vui lòng nhập tên đề thi.');
      return;
    }

    if (_vip) {
      final parsedPrice = int.tryParse(_price.text.trim());
      if (parsedPrice == null || parsedPrice < 1 || parsedPrice > 99999999) {
        _showError('Giá đề VIP phải từ 1 đến 99.999.999 VND.');
        return;
      }
    }

    if (publish) {
      final publishErrors = _validatePublish();
      if (publishErrors.isNotEmpty) {
        final saveDraftInstead = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Đề thi chưa đủ điều kiện xuất bản'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final err in publishErrors.take(8))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $err'),
                    ),
                  if (publishErrors.length > 8)
                    Text('... và ${publishErrors.length - 8} lỗi khác.'),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Tiếp tục sửa'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Lưu thành Bản nháp'),
              ),
            ],
          ),
        );
        if (saveDraftInstead == true) {
          await _save(publish: false);
        }
        return;
      }
    }

    _draftTimer?.cancel();
    setState(() => _saving = true);
    try {
      final api = ref.read(apiClientProvider);
      final targetStatus = publish
          ? 'PUBLISHED'
          : (widget.testId != null ? _originalStatus : 'DRAFT');
      final body = _payload(status: targetStatus);

      if (widget.testId == null) {
        final response = await api.post(
          '$_base${widget.classroomId == null ? '/create' : ''}',
          data: body,
        );
        final id =
            '${response is Map ? (response['data'] ?? response['testId'] ?? '') : response}'
                .replaceAll('"', '')
                .trim();
        if (publish && id.isNotEmpty) {
          await api.patch(
            widget.classroomId == null
                ? '/exam/$id/publish'
                : '$_base/$id/publish',
          );
        }
      } else {
        await api.put(
          widget.classroomId == null
              ? '/exam/update/${widget.testId}'
              : '$_base/${widget.testId}',
          data: body,
        );
        if (publish && _originalStatus != 'PUBLISHED') {
          await api.patch(
            widget.classroomId == null
                ? '/exam/${widget.testId}/publish'
                : '$_base/${widget.testId}/publish',
          );
        }
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
      _dirty = false;
      if (mounted) {
        AppFeedback.toast(
          context,
          publish ? 'Đã lưu và xuất bản đề thi.' : 'Đã lưu bản nháp lên máy chủ.',
          type: FeedbackType.success,
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) _showError(parseApiError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _draftKey,
      jsonEncode(_payload(status: _originalStatus)),
    );
    if (mounted) {
      AppFeedback.toast(
        context,
        'Đã lưu bản nháp tạm trên thiết bị.',
        type: FeedbackType.success,
      );
    }
  }

  Future<void> _upload(Map<String, dynamic> contextItem, String kind) async {
    final audio = kind == 'audio';
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: audio ? ['mp3', 'wav', 'm4a'] : ['jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (picked == null || picked.files.single.bytes == null) return;
    final file = picked.files.single;
    final limit = audio ? 20 * 1024 * 1024 : 5 * 1024 * 1024;
    if (file.size > limit) {
      if (mounted) {
        _showError('Tệp vượt giới hạn ${audio ? 20 : 5} MiB.');
      }
      return;
    }
    try {
      final result = ApiClient.mapData(
        await ref.read(apiClientProvider).upload('/media/upload', {
          'file': MultipartFile.fromBytes(file.bytes!, filename: file.name),
          'folder': audio ? 'exam/audios' : 'exam/images',
          'privateExamMedia': true,
        }),
      );
      if (!mounted) return;
      setState(() {
        contextItem['${kind}Url'] = result['url'];
        contextItem['${kind}PublicId'] = result['publicId'];
        contextItem['${kind}Format'] = result['format'];
        contextItem['${kind}DeliveryType'] =
            result['deliveryType'] ?? 'authenticated';
        _dirty = true;
      });
    } catch (e) {
      if (mounted) _showError(parseApiError(e));
    }
  }

  Future<void> _uploadCover() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (picked == null || picked.files.single.bytes == null) return;
    final file = picked.files.single;
    if (file.size > 5 * 1024 * 1024) {
      if (mounted) _showError('Ảnh bìa không được vượt quá 5 MiB.');
      return;
    }
    try {
      final result = ApiClient.mapData(
        await ref.read(apiClientProvider).upload('/media/upload', {
          'file': MultipartFile.fromBytes(file.bytes!, filename: file.name),
          'folder': 'exam/covers',
          'privateExamMedia': false,
        }),
      );
      if (!mounted) return;
      setState(() {
        _cover.text = '${result['url'] ?? ''}';
        _dirty = true;
      });
    } catch (e) {
      if (mounted) _showError(parseApiError(e));
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    AppFeedback.toast(
      context,
      e is String ? e : parseApiError(e),
      type: FeedbackType.error,
    );
  }

  void _touch() {
    setState(() => _dirty = true);
    _draftTimer?.cancel();
    _draftTimer = Timer(
      const Duration(milliseconds: 1500),
      _persistDraftQuietly,
    );
  }

  Future<void> _persistDraftQuietly() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _draftKey,
      jsonEncode(_payload(status: _originalStatus)),
    );
  }

  Future<bool> _confirmExit() async {
    if (!_dirty || _loadError != null) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Đề chưa được lưu lên máy chủ'),
        content: const Text('Bạn muốn lưu tạm trên thiết bị trước khi thoát?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Tiếp tục chỉnh sửa'),
          ),
          TextButton(
            onPressed: () async {
              await _saveLocal();
              if (c.mounted) Navigator.pop(c, true);
            },
            child: const Text('Lưu tạm & Thoát'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Thoát không lưu'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  Future<void> _showStructureGuide() => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Cấu trúc đề thi TOEIC chuẩn (200 câu)'),
      content: const SingleChildScrollView(
        child: Text(
          '• Part 1 (Câu 1–6): 6 câu mô tả tranh (ảnh + audio, 4 lựa chọn A–D)\n'
          '• Part 2 (Câu 7–31): 25 câu hỏi–đáp (audio, 3 lựa chọn A–C)\n'
          '• Part 3 (Câu 32–70): 13 đoạn hội thoại × 3 câu = 39 câu\n'
          '• Part 4 (Câu 71–100): 10 bài nói ngắn × 3 câu = 30 câu\n'
          '• Part 5 (Câu 101–130): 30 câu điền vào câu đơn\n'
          '• Part 6 (Câu 131–146): 4 đoạn văn × 4 câu = 16 câu\n'
          '• Part 7 (Câu 147–200): 54 câu đọc hiểu (10 bài đơn, 2 bài đôi, 3 bài ba; tách đoạn bằng "--- BÀI ĐỌC 2 ---" / "--- BÀI ĐỌC 3 ---")',
          style: TextStyle(height: 1.5),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Đóng'),
        ),
      ],
    ),
  );

  Future<void> _addPartDialog() async {
    final existing = _parts
        .map((p) => (p['partNumber'] as num?)?.toInt())
        .whereType<int>()
        .toSet();
    final available = [for (var i = 1; i <= 7; i++) if (!existing.contains(i)) i];
    if (available.isEmpty) {
      AppFeedback.toast(
        context,
        'Đề thi đã có đầy đủ cả 7 Part.',
        type: FeedbackType.info,
      );
      return;
    }
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Chọn Part cần thêm'),
        children: [
          for (final p in available)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p),
              child: Text('Part $p (tối đa ${_partMaxQuestions[p]} câu)'),
            ),
        ],
      ),
    );
    if (picked == null) return;
    setState(() {
      _parts.add({
        'partNumber': picked,
        'contextQuestions': <Map<String, dynamic>>[],
      });
      _parts.sort(
        (a, b) => (a['partNumber'] as int).compareTo(b['partNumber'] as int),
      );
      _dirty = true;
    });
  }

  int _nextQuestionNumberForPart(Map<String, dynamic> part) {
    final contexts = (part['contextQuestions'] as List)
        .cast<Map<String, dynamic>>();
    var maxNum = 0;
    for (final c in contexts) {
      for (final q in (c['questions'] as List).cast<Map<String, dynamic>>()) {
        final numVal = (q['questionNumber'] as num?)?.toInt() ?? 0;
        if (numVal > maxNum) maxNum = numVal;
      }
    }
    if (maxNum > 0) return maxNum + 1;
    final pNum = (part['partNumber'] as num?)?.toInt() ?? 1;
    return _partDefaultStart[pNum] ?? 1;
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_dirty || _loadError != null,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      final shouldLeave = await _confirmExit();
      if (!mounted || !shouldLeave) return;
      navigator.pop();
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.testId == null ? 'Soạn đề thi' : 'Sửa đề thi'),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? ErrorView(
                message: parseApiError(
                  _loadError!,
                  fallback: 'Không tải được dữ liệu đề thi.',
                ),
                onRetry: _load,
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.all(16),
                      children: [
                        TextField(
                          controller: _title,
                          onChanged: (_) => _touch(),
                          decoration: const InputDecoration(
                            labelText: 'Tên đề thi *',
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (_cover.text.trim().isNotEmpty) ...[
                          Stack(
                            alignment: Alignment.topRight,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: Image.network(
                                  _cover.text.trim(),
                                  height: 140,
                                  width: double.infinity,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => const SizedBox(
                                    height: 60,
                                    child: Center(
                                      child: Text('Không xem trước được ảnh bìa.'),
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Xóa ảnh bìa',
                                onPressed: () => setState(() {
                                  _cover.clear();
                                  _dirty = true;
                                }),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: _uploadCover,
                              icon: const Icon(Icons.image_outlined),
                              label: const Text('Tải ảnh bìa'),
                            ),
                          ],
                        ),
                        TextField(
                          controller: _cover,
                          onChanged: (_) => _touch(),
                          decoration: const InputDecoration(
                            labelText: 'URL ảnh bìa',
                          ),
                        ),
                        if (widget.classroomId == null) ...[
                          SwitchListTile(
                            title: const Text('Đề VIP'),
                            value: _vip,
                            onChanged: (v) => setState(() {
                              _vip = v;
                              _dirty = true;
                            }),
                          ),
                          if (_vip)
                            TextField(
                              controller: _price,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => _touch(),
                              decoration: const InputDecoration(
                                labelText: 'Giá VIP (1 – 99.999.999 VND)',
                              ),
                            ),
                        ],
                        if (widget.testId == null) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final name in const [
                                'Full Test 200',
                                'Listening 100',
                                'Reading 100',
                                'Mini Test 50',
                              ])
                                ActionChip(
                                  label: Text(name),
                                  onPressed: () => setState(() {
                                    _parts = _template(name);
                                    _dirty = true;
                                  }),
                                ),
                              ActionChip(
                                avatar: const Icon(
                                  Icons.info_outline,
                                  size: 16,
                                ),
                                label: const Text('Cấu trúc đề'),
                                onPressed: _showStructureGuide,
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        for (final part in _parts) _partEditor(part),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: _addPartDialog,
                            icon: const Icon(Icons.add),
                            label: const Text('Thêm Part'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    elevation: 4,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: _saveLocal,
                              child: const Text('Lưu tạm'),
                            ),
                            OutlinedButton(
                              onPressed: _saving ? null : () => _save(),
                              child: const Text('Lưu bản nháp'),
                            ),
                            FilledButton(
                              onPressed: _saving
                                  ? null
                                  : () => _save(publish: true),
                              child: Text(
                                _saving ? 'Đang lưu…' : 'Lưu & Xuất bản',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    ),
  );

  Widget _partEditor(Map<String, dynamic> part) {
    final partNumber = (part['partNumber'] as num?)?.toInt() ?? 1;
    final contexts = (part['contextQuestions'] as List)
        .cast<Map<String, dynamic>>();
    final partCount = contexts.fold<int>(
      0,
      (n, c) => n + (c['questions'] as List).length,
    );
    final maxAllowed = _partMaxQuestions[partNumber] ?? 54;

    return Card(
      key: ObjectKey(part),
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: const BorderSide(color: EditorialColors.line),
      ),
      child: ExpansionTile(
        title: Text(
          'Part $partNumber · $partCount/$maxAllowed câu',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: 'Xóa Part',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setState(() {
                _parts.remove(part);
                _dirty = true;
              }),
            ),
          ),
          for (final ctx in contexts) _contextEditor(ctx, part, partCount, maxAllowed),
          if (partCount < maxAllowed)
            TextButton.icon(
              onPressed: () => setState(() {
                final nextOrder = _nextQuestionNumberForPart(part);
                contexts.add({
                  'audioUrl': null,
                  'imageUrl': null,
                  'paragraph': '',
                  'transcript': '',
                  'translation': '',
                  'orderIndex': nextOrder,
                  'questions': [_question(nextOrder)],
                });
                _dirty = true;
              }),
              icon: const Icon(Icons.add),
              label: const Text('Thêm cụm câu hỏi'),
            ),
        ],
      ),
    );
  }

  Widget _contextEditor(
    Map<String, dynamic> ctx,
    Map<String, dynamic> part,
    int partCount,
    int maxAllowed,
  ) {
    final partNumber = (part['partNumber'] as num?)?.toInt() ?? 1;
    final questions = (ctx['questions'] as List).cast<Map<String, dynamic>>();
    final ctxHash = identityHashCode(ctx);

    Widget field(String key, String label, {int lines = 1}) => TextFormField(
      key: ValueKey('ctx_${ctxHash}_$key'),
      initialValue: '${ctx[key] ?? ''}',
      minLines: lines,
      maxLines: lines == 1 ? 1 : null,
      decoration: InputDecoration(labelText: label),
      onChanged: (v) {
        ctx[key] = v;
        _touch();
      },
    );

    return Padding(
      key: ObjectKey(ctx),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cụm câu ${ctx['orderIndex'] ?? ''}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          if ([1, 2, 3, 4].contains(partNumber))
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${ctx['audioUrl'] ?? 'Chưa có audio'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (ctx['audioUrl'] != null)
                  IconButton(
                    tooltip: 'Xóa audio',
                    onPressed: () => setState(() {
                      ctx['audioUrl'] = null;
                      ctx.remove('audioPublicId');
                      ctx.remove('audioFormat');
                      ctx.remove('audioDeliveryType');
                      _dirty = true;
                    }),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                IconButton(
                  tooltip: 'Tải audio lên',
                  onPressed: () => _upload(ctx, 'audio'),
                  icon: const Icon(Icons.audiotrack),
                ),
              ],
            ),
          if ([1, 2, 3, 4, 7].contains(partNumber))
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${ctx['imageUrl'] ?? 'Chưa có ảnh'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (ctx['imageUrl'] != null)
                  IconButton(
                    tooltip: 'Xóa ảnh',
                    onPressed: () => setState(() {
                      ctx['imageUrl'] = null;
                      ctx.remove('imagePublicId');
                      ctx.remove('imageFormat');
                      ctx.remove('imageDeliveryType');
                      _dirty = true;
                    }),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                IconButton(
                  tooltip: 'Tải ảnh lên',
                  onPressed: () => _upload(ctx, 'image'),
                  icon: const Icon(Icons.image),
                ),
              ],
            ),
          if ([6, 7].contains(partNumber)) ...[
            field('paragraph', 'Bài đọc / đoạn văn', lines: 4),
            if (partNumber == 7)
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () {
                      final cur = (ctx['paragraph'] ?? '').toString();
                      if (!cur.contains('--- BÀI ĐỌC 2 ---')) {
                        setState(() {
                          ctx['paragraph'] = '$cur\n\n--- BÀI ĐỌC 2 ---\n\n';
                          _dirty = true;
                        });
                      }
                    },
                    child: const Text('+ Bài đọc 2'),
                  ),
                  TextButton(
                    onPressed: () {
                      final cur = (ctx['paragraph'] ?? '').toString();
                      if (!cur.contains('--- BÀI ĐỌC 3 ---')) {
                        setState(() {
                          ctx['paragraph'] = '$cur\n\n--- BÀI ĐỌC 3 ---\n\n';
                          _dirty = true;
                        });
                      }
                    },
                    child: const Text('+ Bài đọc 3'),
                  ),
                ],
              ),
          ],
          if (partNumber <= 4) field('transcript', 'Transcript', lines: 3),
          field('translation', 'Bản dịch', lines: 3),
          for (final q in questions)
            _questionEditor(q, partNumber, questions),
          if (partCount < maxAllowed &&
              !(partNumber == 7 && questions.length >= 5))
            TextButton.icon(
              onPressed: () => setState(() {
                questions.add(_question(_nextQuestionNumberForPart(part)));
                _dirty = true;
              }),
              icon: const Icon(Icons.add),
              label: const Text('Thêm câu hỏi'),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => setState(() {
                (part['contextQuestions'] as List).remove(ctx);
                _dirty = true;
              }),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Xóa cụm'),
            ),
          ),
          const Divider(),
        ],
      ),
    );
  }

  Widget _questionEditor(
    Map<String, dynamic> q,
    int part,
    List<Map<String, dynamic>> questions,
  ) {
    final qHash = identityHashCode(q);
    final allowedAnswers = ['A', 'B', 'C', if (part != 2) 'D'];
    final currentAnswer = '${q['correctAnswer'] ?? 'A'}';
    final safeAnswer = allowedAnswers.contains(currentAnswer)
        ? currentAnswer
        : 'A';

    return ExpansionTile(
      key: ObjectKey(q),
      title: Text(
        'Câu ${q['questionNumber'] ?? ''} · ${q['questionContent'] ?? ''}',
      ),
      children: [
        TextFormField(
          key: ValueKey('q_${qHash}_number'),
          initialValue: '${q['questionNumber'] ?? ''}',
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Số câu'),
          onChanged: (v) {
            q['questionNumber'] = int.tryParse(v);
            _touch();
          },
        ),
        for (final key in [
          'questionContent',
          'optionA',
          'optionB',
          'optionC',
          if (part != 2) 'optionD',
          'explanation',
        ])
          TextFormField(
            key: ValueKey('q_${qHash}_$key'),
            initialValue: '${q[key] ?? ''}',
            decoration: InputDecoration(
              labelText: switch (key) {
                'questionContent' => 'Nội dung câu hỏi',
                'optionA' => 'Đáp án A',
                'optionB' => 'Đáp án B',
                'optionC' => 'Đáp án C',
                'optionD' => 'Đáp án D',
                _ => 'Giải thích',
              },
            ),
            onChanged: (v) {
              q[key] = v;
              _touch();
            },
          ),
        DropdownButtonFormField<String>(
          key: ValueKey('q_${qHash}_correct_$safeAnswer'),
          initialValue: safeAnswer,
          decoration: const InputDecoration(labelText: 'Đáp án đúng'),
          items: allowedAnswers
              .map((a) => DropdownMenuItem(value: a, child: Text(a)))
              .toList(),
          onChanged: (v) {
            q['correctAnswer'] = v;
            _touch();
          },
        ),
        TextButton.icon(
          onPressed: () => setState(() {
            questions.remove(q);
            _dirty = true;
          }),
          icon: const Icon(Icons.delete_outline),
          label: const Text('Xóa câu hỏi'),
        ),
      ],
    );
  }
}

/// Màn hình Quản lý Đề thi riêng của Lớp học (dành cho Giáo viên chủ lớp).
class ClassroomTestsScreen extends ConsumerStatefulWidget {
  const ClassroomTestsScreen({super.key, required this.classroomId});
  final String classroomId;

  @override
  ConsumerState<ClassroomTestsScreen> createState() =>
      _ClassroomTestsScreenState();
}

class _ClassroomTestsScreenState extends ConsumerState<ClassroomTestsScreen> {
  List<Map<String, dynamic>> _tests = [];
  bool _loading = true;
  Object? _error;
  String get _path => '/exam/classrooms/${widget.classroomId}/tests';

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
      _tests = ApiClient.listData(
        await ref
            .read(apiClientProvider)
            .get(_path, query: {'numberPage': 1, 'sizeOfPage': 100}),
      );
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _publish(Map<String, dynamic> test) async {
    final id = '${test['id'] ?? ''}';
    try {
      await ref.read(apiClientProvider).patch('$_path/$id/publish');
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã xuất bản đề thi lớp.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(context, parseApiError(e), type: FeedbackType.error);
      }
    }
  }

  Future<void> _delete(Map<String, dynamic> test) async {
    final id = '${test['id'] ?? ''}';
    final yes = await AppFeedback.confirm(
      context,
      title: 'Xóa đề lớp?',
      message: 'Thao tác này bị từ chối nếu đề đã có kết quả hoặc bài tập.',
      confirmLabel: 'Xóa',
      destructive: true,
    );
    if (yes != true) return;
    try {
      await ref.read(apiClientProvider).delete('$_path/$id');
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã xóa đề lớp.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(context, parseApiError(e), type: FeedbackType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Đề thi riêng của lớp'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () async {
        final changed = await context.push<bool>(
          '/classrooms/${widget.classroomId}/tests/new',
        );
        if (changed == true) _load();
      },
      icon: const Icon(Icons.add),
      label: const Text('Tạo đề'),
    ),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? ErrorView(
                message: parseApiError(
                  _error!,
                  fallback: 'Không tải được đề thi riêng của lớp.',
                ),
                onRetry: _load,
              )
            : _tests.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  EmptyView(message: 'Lớp chưa có đề thi riêng.'),
                ],
              )
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: _tests.length,
                itemBuilder: (context, index) {
                  final test = _tests[index];
                  final id = '${test['id'] ?? ''}';
                  return Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(3),
                      side: const BorderSide(color: EditorialColors.lineLight),
                    ),
                    child: ListTile(
                      title: Text('${test['titleTest'] ?? 'Đề thi'}'),
                      subtitle: Text('${test['status'] ?? ''}'),
                      onTap: () async {
                        final changed = await context.push<bool>(
                          '/classrooms/${widget.classroomId}/tests/$id/edit',
                        );
                        if (changed == true) _load();
                      },
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'publish') _publish(test);
                          if (v == 'delete') _delete(test);
                        },
                        itemBuilder: (_) => [
                          if (test['status'] == 'DRAFT')
                            const PopupMenuItem(
                              value: 'publish',
                              child: Text('Xuất bản'),
                            ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Xóa'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    ),
  );
}
