import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/theme/editorial_typography.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/role_utils.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../ai/presentation/ai_assistant_sheet.dart';
import '../../auth/application/auth_controller.dart';
import '../../payments/data/payments_repository.dart';
import '../../results/data/results_repository.dart';
import '../data/courses_repository.dart';

/// Màn hình Chi tiết đề thi:
/// Hiển thị quyền truy cập (Miễn phí / VIP kèm nút mở khóa PayOS),
/// 4 tab (Luyện tập từng phần, Làm Full Test, Chép chính tả, Thảo luận)
/// và lịch sử làm bài của riêng đề đang mở.
class CourseDetailScreen extends ConsumerStatefulWidget {
  const CourseDetailScreen({super.key, required this.testId});
  final String testId;

  @override
  ConsumerState<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends ConsumerState<CourseDetailScreen> {
  Map<String, dynamic>? _access;
  List<Map<String, dynamic>> _comments = [];
  List<Map<String, dynamic>> _history = [];
  bool _loading = true;
  bool _commentsLoading = false;
  bool _historyLoading = false;
  Object? _error;
  Object? _commentsError;
  Object? _historyError;
  int _tab = 0;

  // Cấu hình Luyện tập từng phần: chọn nhiều Part và nhập giới hạn phút (1-300 hoặc 0/trống = không giới hạn).
  final Set<int> _selectedParts = {1};
  final _durationController = TextEditingController();

  // Cấu hình Nghe chép chính tả.
  final Set<int> _dictationParts = {1, 2, 3, 4};
  double _dictationSpeed = 1.0;

  final _commentController = TextEditingController();
  bool _posting = false;
  bool _historyLoaded = false;
  String? _editingId;
  final _editController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAccess();
    _loadComments();
    if (ref.read(authControllerProvider).valueOrNull != null) {
      _historyLoaded = true;
      _loadHistory();
    }
  }

  Future<void> _loadAccess() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _access = await ref
          .read(coursesRepositoryProvider)
          .access(widget.testId);
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadComments() async {
    setState(() {
      _commentsLoading = true;
      _commentsError = null;
    });
    try {
      _comments = await ref
          .read(coursesRepositoryProvider)
          .comments(widget.testId);
    } catch (e) {
      _commentsError = e;
    }
    if (mounted) setState(() => _commentsLoading = false);
  }

  Future<void> _loadHistory() async {
    final user = ref.read(authControllerProvider).valueOrNull;
    if (user == null) return;
    setState(() {
      _historyLoading = true;
      _historyError = null;
    });
    try {
      _history = await ref
          .read(resultsRepositoryProvider)
          .history(testId: widget.testId);
    } catch (e) {
      _historyError = e;
    }
    if (mounted) setState(() => _historyLoading = false);
  }

  Future<void> _refresh() async {
    await _loadAccess();
    if (_tab == 3) await _loadComments();
    if (ref.read(authControllerProvider).valueOrNull != null) {
      await _loadHistory();
    }
  }

  @override
  void dispose() {
    _durationController.dispose();
    _commentController.dispose();
    _editController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider, (previous, next) {
      if (next.valueOrNull != null && !_historyLoaded) {
        _historyLoaded = true;
        _loadHistory();
      }
    });
    final user = ref.watch(authControllerProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết đề thi')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: _loading
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(
                      height: 400,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                )
              : _error != null
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 400,
                      child: ErrorView(
                        message: parseApiError(
                          _error!,
                          fallback: 'Không tải được thông tin đề thi.',
                        ),
                        onRetry: _loadAccess,
                      ),
                    ),
                  ],
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    _header(),
                    const SizedBox(height: 16),
                    _tabs(),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: _tabBody(user),
                    ),
                    if (user != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _historySection(),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _header() {
    final access = _access ?? {};
    final vip = access['isVip'] == true;
    final title = (access['titleTest'] ?? 'Đề thi TOEIC').toString();
    final priceText = access['vipPriceVnd'] != null
        ? DateTimeUtils.formatVnd(access['vipPriceVnd'])
        : '';
    final isAdmin = RoleUtils.isAdmin(
      ref.watch(authControllerProvider).valueOrNull,
    );
    final allowed = access['hasAccess'] == true || !vip || isAdmin;

    return Container(
      decoration: const BoxDecoration(
        color: EditorialColors.secondary,
        border: Border(bottom: BorderSide(color: EditorialColors.lineLight)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              AppAssets.courseDetailOcean,
              fit: BoxFit.cover,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: .70),
                    Colors.white.withValues(alpha: .94),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
          const Text(
            'Trang chủ  /  Đề thi  /',
            style: TextStyle(color: EditorialColors.muted),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              const _Tag('Bộ đề TOEIC'),
              _Tag(
                vip
                    ? 'VIP${priceText.isEmpty ? '' : ' · $priceText'}'
                    : 'Miễn phí',
                accent: vip,
              ),
              if (vip && allowed) const _Tag('Đã mở khóa', accent: true),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 28,
              height: 1.12,
              fontWeight: FontWeight.w700,
              color: EditorialColors.primary,
            ),
          ),
          if (!allowed) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: EditorialColors.accentSoft,
                border: Border.all(color: EditorialColors.line),
              ),
              child: Text(
                vip
                    ? 'Đề thi VIP. Tài khoản hiện tại chưa mở khóa đề này.'
                    : 'Bạn hiện chưa có quyền truy cập đề thi này.',
                style: const TextStyle(color: EditorialColors.text),
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'Điểm quy đổi hiển thị hiện là ước tính; kết quả có thể khác bảng scaled score chính thức của từng đề TOEIC.',
            style: TextStyle(color: EditorialColors.muted, height: 1.4),
          ),
          if (vip && !allowed && !isAdmin) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: _buyVip,
                icon: const Icon(Icons.lock_open_outlined),
                label: Text(
                  priceText.isEmpty
                      ? 'Mở khóa đề VIP'
                      : 'Mở khóa đề VIP — $priceText',
                ),
              ),
            ),
          ],
        ],
      ),
    ),
        ],
      ),
    );
  }

  Widget _tabs() => SizedBox(
    height: 58,
    child: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      scrollDirection: Axis.horizontal,
      children: [
        for (var i = 0; i < 4; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(
                [
                  'Luyện tập từng phần',
                  'Làm Full Test',
                  'Chép chính tả',
                  'Thảo luận (${_comments.length})',
                ][i],
              ),
              selected: _tab == i,
              onSelected: (_) {
                setState(() => _tab = i);
                if (i == 3 && _comments.isEmpty && _commentsError == null) {
                  _loadComments();
                }
              },
            ),
          ),
      ],
    ),
  );

  Widget _tabBody(Map<String, dynamic>? user) => switch (_tab) {
    0 => _partTab(user),
    1 => _fullTab(user),
    2 => _dictationTab(user),
    _ => _commentsTab(user),
  };

  Widget _panel(Widget child) => Card(
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(3),
      side: const BorderSide(color: EditorialColors.line),
    ),
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );

  Widget _partTab(Map<String, dynamic>? user) => _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            border: Border.all(color: const Color(0xFFFDE68A)),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Row(
            children: [
              Image.asset(
                AppAssets.tobyStudyingBook,
                width: 34,
                height: 34,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Mẹo từ Nuna: Luyện từng phần và chọn mức thời gian phù hợp giúp bạn làm chắc từng dạng câu hỏi trước khi thi Full Test.',
                  style: TextStyle(fontSize: 13, height: 1.35),
                ),
              ),
            ],
          ),
        ),
        const Text(
          'Chọn phần thi bạn muốn làm',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var part = 1; part <= 7; part++)
              SizedBox(
                height: 48,
                child: FilterChip(
                  label: Text('Part $part'),
                  selected: _selectedParts.contains(part),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _selectedParts.add(part);
                    } else {
                      _selectedParts.remove(part);
                    }
                  }),
                ),
              ),
            SizedBox(
              height: 48,
              child: FilterChip(
                label: const Text('Chọn tất cả'),
                selected: _selectedParts.length == 7,
                onSelected: (selected) => setState(() {
                  _selectedParts
                    ..clear()
                    ..addAll(selected ? [1, 2, 3, 4, 5, 6, 7] : []);
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _durationController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Giới hạn thời gian (phút)',
            hintText: '1–300 phút (để trống hoặc 0 = Không giới hạn)',
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => _begin(user),
            child: const Text('Bắt đầu luyện tập'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            onPressed: () =>
                showAiAssistantSheet(context, pageContext: 'course-detail'),
            icon: Image.asset(
              AppAssets.tobyUsingLaptop,
              width: 22,
              height: 22,
              fit: BoxFit.contain,
            ),
            label: const Text('Hỏi Nuna kinh nghiệm làm đề'),
          ),
        ),
      ],
    ),
  );

  Widget _fullTab(Map<String, dynamic>? user) => _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Notice(
          text:
              'Sẵn sàng để bắt đầu Full Test. Bạn cần dành ra 120 phút cho bài thi 200 câu.',
        ),
        const SizedBox(height: 12),
        const Text('Tốc độ phát âm thanh mặc định: Bình thường (1.0×)'),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => _begin(user),
            child: const Text('Bắt đầu làm Full Test (200 câu)'),
          ),
        ),
      ],
    ),
  );

  Widget _dictationTab(Map<String, dynamic>? user) => _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Chép chính tả',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text('Luyện nghe và chép lại nội dung của các phần Listening.'),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var part = 1; part <= 4; part++)
              SizedBox(
                height: 48,
                child: FilterChip(
                  label: Text('Part $part'),
                  selected: _dictationParts.contains(part),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _dictationParts.add(part);
                    } else {
                      _dictationParts.remove(part);
                    }
                  }),
                ),
              ),
            SizedBox(
              height: 48,
              child: FilterChip(
                label: const Text('Tất cả'),
                selected: _dictationParts.length == 4,
                onSelected: (selected) => setState(() {
                  _dictationParts
                    ..clear()
                    ..addAll(selected ? [1, 2, 3, 4] : []);
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<double>(
          initialValue: _dictationSpeed,
          decoration: const InputDecoration(
            labelText: 'Tốc độ phát âm thanh mặc định',
          ),
          items: const [
            DropdownMenuItem(value: 0.75, child: Text('0.75× (Chậm)')),
            DropdownMenuItem(value: 1.0, child: Text('1.0× (Chuẩn)')),
            DropdownMenuItem(value: 1.25, child: Text('1.25× (Nhanh vừa)')),
            DropdownMenuItem(value: 1.5, child: Text('1.5× (Nhanh)')),
          ],
          onChanged: (value) => setState(() => _dictationSpeed = value ?? 1.0),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => _begin(user),
            child: const Text('Bắt đầu chép chính tả'),
          ),
        ),
      ],
    ),
  );

  void _begin(Map<String, dynamic>? user) {
    if (_tab == 0 && _selectedParts.isEmpty) {
      AppFeedback.toast(
        context,
        'Vui lòng chọn ít nhất một Part để luyện tập.',
        type: FeedbackType.warning,
      );
      return;
    }
    if (_tab == 2 && _dictationParts.isEmpty) {
      AppFeedback.toast(
        context,
        'Vui lòng chọn ít nhất một Part Listening.',
        type: FeedbackType.warning,
      );
      return;
    }

    int? durationMinutes;
    if (_tab == 0) {
      final raw = _durationController.text.trim();
      if (raw.isNotEmpty) {
        final parsed = int.tryParse(raw);
        if (parsed == null || parsed < 0 || parsed > 300) {
          AppFeedback.toast(
            context,
            'Thời gian giới hạn phải từ 1 đến 300 phút (hoặc để trống / 0 để không giới hạn).',
            type: FeedbackType.warning,
          );
          return;
        }
        durationMinutes = parsed == 0 ? null : parsed;
      }
    }

    if (user == null) {
      context.push(
        '/login?from=${Uri.encodeComponent('/courses/${widget.testId}')}',
      );
      return;
    }

    final allowed =
        _access?['hasAccess'] == true || _access?['isVip'] != true;
    if (!allowed) {
      AppFeedback.toast(
        context,
        'Tài khoản chưa có quyền truy cập đề thi này.',
        type: FeedbackType.warning,
      );
      return;
    }

    if (_tab == 2) {
      final parts = (_dictationParts.toList()..sort()).join(',');
      context.push(
        '/courses/${widget.testId}/dictation?parts=$parts&speed=$_dictationSpeed',
      );
      return;
    }

    if (_tab == 0) {
      final parts = (_selectedParts.toList()..sort()).join(',');
      final durationParam = durationMinutes != null
          ? '&duration=$durationMinutes'
          : '';
      context.push(
        '/courses/${widget.testId}/take?mode=part&parts=$parts$durationParam',
      );
      return;
    }

    context.push('/courses/${widget.testId}/take?mode=fulltest&duration=120');
  }

  Future<void> _buyVip() async {
    if (ref.read(authControllerProvider).valueOrNull == null) {
      context.push(
        '/login?from=${Uri.encodeComponent('/courses/${widget.testId}')}',
      );
      return;
    }
    try {
      final checkout = await ref
          .read(paymentsRepositoryProvider)
          .checkoutVip(widget.testId);
      final transactionReference = (checkout['transactionReference'] ?? '')
          .toString();
      final checkoutUrl = (checkout['checkoutUrl'] ?? '').toString();
      if (transactionReference.isEmpty || checkoutUrl.isEmpty) {
        throw const FormatException(
          'Phản hồi thanh toán thiếu thông tin PayOS.',
        );
      }
      if (!mounted) return;
      context.push(
        '/payment/result?txnRef=${Uri.encodeComponent(transactionReference)}',
        extra: {'checkoutUrl': checkoutUrl, 'testId': widget.testId},
      );
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(context, parseApiError(e), type: FeedbackType.error);
      }
    }
  }

  Widget _commentsTab(Map<String, dynamic>? user) {
    if (_commentsLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (_commentsError != null) {
      return ErrorView(
        message: parseApiError(
          _commentsError!,
          fallback: 'Không tải được bình luận.',
        ),
        onRetry: _loadComments,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Thảo luận về đề thi này (${_comments.length})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _commentController,
                minLines: 3,
                maxLines: 6,
                maxLength: 2000,
                enabled: user != null && !_posting,
                decoration: InputDecoration(
                  hintText: user == null
                      ? 'Đăng nhập để tham gia thảo luận.'
                      : 'Chia sẻ cảm nghĩ, câu hỏi hoặc kinh nghiệm giải đề của bạn...',
                  alignLabelWithHint: true,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: user == null || _posting ? null : _addComment,
                    icon: const Icon(Icons.send),
                    label: Text(_posting ? 'Đang gửi...' : 'Gửi bình luận'),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_comments.isEmpty)
          const EmptyView(
            message: 'Chưa có bình luận. Hãy chia sẻ cảm nghĩ đầu tiên.',
          ),
        for (final comment in _comments) _commentCard(comment, user),
      ],
    );
  }

  Future<void> _addComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty || content.length > 2000) {
      AppFeedback.toast(
        context,
        'Bình luận phải có từ 1 đến 2000 ký tự.',
        type: FeedbackType.warning,
      );
      return;
    }
    setState(() => _posting = true);
    try {
      await ref
          .read(coursesRepositoryProvider)
          .addComment(widget.testId, content);
      _commentController.clear();
      await _loadComments();
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(context, parseApiError(e), type: FeedbackType.error);
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Widget _commentCard(
    Map<String, dynamic> comment,
    Map<String, dynamic>? user,
  ) {
    final owner =
        user != null &&
        comment['authorId']?.toString() == user['id']?.toString();
    final admin = RoleUtils.isAdmin(user);
    final editing = _editingId == comment['id']?.toString();
    final authorName = (comment['authorName'] ?? 'Người dùng').toString();

    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                child: Text(
                  authorName.isEmpty
                      ? '?'
                      : authorName.substring(0, 1).toUpperCase(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  authorName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (comment['authorRole'] == 'ROLE_ADMIN')
                const _Tag('Quản trị viên'),
              if (comment['authorRole'] == 'ROLE_TEACHER')
                const _Tag('Giáo viên', accent: true),
              if (owner || admin)
                PopupMenuButton<String>(
                  tooltip: 'Tùy chọn bình luận',
                  onSelected: (value) {
                    if (value == 'edit') _editComment(comment);
                    if (value == 'delete') _deleteComment(comment);
                  },
                  itemBuilder: (_) => [
                    if (owner)
                      const PopupMenuItem(value: 'edit', child: Text('Sửa')),
                    const PopupMenuItem(value: 'delete', child: Text('Xóa')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (editing)
            TextField(
              controller: _editController,
              minLines: 2,
              maxLines: 5,
              maxLength: 2000,
            )
          else
            Text(
              (comment['content'] ?? '').toString(),
              style: const TextStyle(height: 1.45),
            ),
          if (editing)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                SizedBox(
                  height: 48,
                  child: TextButton(
                    onPressed: () => setState(() => _editingId = null),
                    child: const Text('Hủy'),
                  ),
                ),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () => _saveEdit(comment),
                    child: const Text('Lưu'),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 6),
          Text(
            DateTimeUtils.formatDateTime(comment['createdAt']),
            style: const TextStyle(fontSize: 12, color: EditorialColors.muted),
          ),
        ],
      ),
    );
  }

  void _editComment(Map<String, dynamic> comment) {
    setState(() {
      _editingId = comment['id'].toString();
      _editController.text = (comment['content'] ?? '').toString();
    });
  }

  Future<void> _saveEdit(Map<String, dynamic> comment) async {
    final content = _editController.text.trim();
    if (content.isEmpty || content.length > 2000) {
      AppFeedback.toast(
        context,
        'Bình luận phải có từ 1 đến 2000 ký tự.',
        type: FeedbackType.warning,
      );
      return;
    }
    try {
      await ref
          .read(coursesRepositoryProvider)
          .updateComment(comment['id'].toString(), content);
      setState(() => _editingId = null);
      await _loadComments();
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(context, parseApiError(e), type: FeedbackType.error);
      }
    }
  }

  Future<void> _deleteComment(Map<String, dynamic> comment) async {
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'Xóa bình luận',
      message: 'Bạn có chắc muốn xóa bình luận này?',
      confirmLabel: 'Xóa',
      destructive: true,
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(coursesRepositoryProvider)
          .deleteComment(comment['id'].toString());
      await _loadComments();
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(context, parseApiError(e), type: FeedbackType.error);
      }
    }
  }

  Widget _historySection() {
    if (_historyLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (_historyError != null) {
      return ErrorView(
        message: parseApiError(
          _historyError!,
          fallback: 'Không tải được lịch sử làm bài.',
        ),
        onRetry: _loadHistory,
      );
    }
    if (_history.isEmpty) {
      return _panel(
        const EmptyView(message: 'Chưa có kết quả làm bài cho đề này.'),
      );
    }
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kết quả làm bài của bạn (${_history.length})',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const Divider(),
          for (final row in _history) _HistoryRowTile(row: row, testId: widget.testId),
        ],
      ),
    );
  }
}

class _HistoryRowTile extends StatelessWidget {
  const _HistoryRowTile({required this.row, required this.testId});
  final Map<String, dynamic> row;
  final String testId;

  @override
  Widget build(BuildContext context) {
    final resultId = row['id']?.toString() ?? '';
    final scoreType = (row['scoreType'] ?? '').toString();
    final isScaled = scoreType == 'ESTIMATED_SCALED';
    final score = row['score'] ?? row['correctCount'] ?? 0;
    final total = row['totalQuestions'] ?? 0;
    final lc = row['listeningScore'];
    final rc = row['readingScore'];
    final dateText = DateTimeUtils.formatDateTime(row['createdAt']);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        isScaled ? '$score / 990 điểm (Ước tính)' : '$score / $total câu đúng',
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontFeatures: EditorialTypography.tabularFigures,
        ),
      ),
      subtitle: Text(
        '${isScaled && lc != null && rc != null ? 'Nghe $lc · Đọc $rc · ' : ''}$dateText',
        style: const TextStyle(fontSize: 13, color: EditorialColors.muted),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: resultId.isEmpty
          ? null
          : () => context.push('/results/$resultId?testId=$testId'),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, {this.accent = false});
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: accent ? EditorialColors.accentSoft : Colors.white,
      border: Border.all(color: EditorialColors.lineLight),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: accent ? EditorialColors.accent : EditorialColors.text,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    color: const Color(0xFFFFFBEB),
    child: Text(text, style: const TextStyle(color: Color(0xFF92400E))),
  );
}
