// ignore_for_file: curly_braces_in_flow_control_structures

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../auth/application/auth_controller.dart';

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
  int _selectedPart = 1;
  int _duration = 0;
  final Set<int> _dictationParts = {1, 2, 3, 4};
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
          .read(authRepositoryProvider)
          .examAccess(widget.testId);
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
          .read(authRepositoryProvider)
          .examComments(widget.testId);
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
          .read(authRepositoryProvider)
          .history(testId: widget.testId);
    } catch (e) {
      _historyError = e;
    }
    if (mounted) setState(() => _historyLoading = false);
  }

  Future<void> _refresh() async {
    await _loadAccess();
    if (_tab == 3) await _loadComments();
    if (ref.read(authControllerProvider).valueOrNull != null)
      await _loadHistory();
  }

  @override
  void dispose() {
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
                        message: 'Không tải được thông tin đề thi.',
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
    final price = access['vipPriceVnd'];
    final allowed = access['hasAccess'] == true || !vip;
    return Container(
      color: EditorialColors.secondary,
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
                    ? 'VIP · ${price == null ? '' : '${NumberFormat('#,##0', 'vi_VN').format(price)} đ'}'
                    : 'Miễn phí',
                accent: vip,
              ),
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
              child: const Text(
                'Đề thi VIP. Tài khoản hiện tại chưa có quyền truy cập.',
                style: TextStyle(color: EditorialColors.text),
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'Điểm quy đổi hiển thị hiện là ước tính; kết quả có thể khác bảng scaled score chính thức của từng đề TOEIC.',
            style: TextStyle(color: EditorialColors.muted, height: 1.4),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: () => _buyVip(),
              icon: const Icon(Icons.lock_open_outlined),
              label: const Text('Mua quyền truy cập đề thi'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() => SizedBox(
    height: 58,
    child: ListView(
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
                if (i == 3 && _comments.isEmpty && _commentsError == null)
                  _loadComments();
              },
            ),
          ),
      ],
    ),
  );

  Widget _tabBody(Map<String, dynamic>? user) {
    switch (_tab) {
      case 0:
        return _partTab(user);
      case 1:
        return _fullTab(user);
      case 2:
        return _dictationTab(user);
      default:
        return _commentsTab(user);
    }
  }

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
                child: ChoiceChip(
                  label: Text('Part $part'),
                  selected: _selectedPart == part,
                  onSelected: (_) => setState(() => _selectedPart = part),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<int>(
          initialValue: _duration,
          decoration: const InputDecoration(labelText: 'Giới hạn thời gian'),
          items: const [
            DropdownMenuItem(value: 0, child: Text('Không giới hạn')),
            DropdownMenuItem(value: 15, child: Text('15 phút')),
            DropdownMenuItem(value: 30, child: Text('30 phút')),
            DropdownMenuItem(value: 45, child: Text('45 phút')),
          ],
          onChanged: (v) => setState(() => _duration = v ?? 0),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => _begin(user, 'Luyện tập từng phần'),
            child: const Text('Bắt đầu luyện tập'),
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
          text: 'Sẵn sàng để bắt đầu Full Test. Bạn cần dành ra 120 phút cho bài thi 200 câu.',
        ),
        const SizedBox(height: 12),
        const Text('Tốc độ phát âm thanh mặc định: Bình thường (1.0×)'),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => _begin(user, 'Full Test'),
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
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => _begin(user, 'Chép chính tả'),
            child: const Text('Bắt đầu chép chính tả'),
          ),
        ),
      ],
    ),
  );

  void _begin(Map<String, dynamic>? user, String activity) {
    if (_tab == 2 && _dictationParts.isEmpty) {
      AppFeedback.toast(context, 'Vui lòng chọn ít nhất một Part.');
      return;
    }
    if (user == null) {
      context.push('/login');
      return;
    }
    if (_access?['hasAccess'] == false && _access?['isVip'] == true) {
      AppFeedback.toast(
        context,
        'Tài khoản chưa có quyền truy cập đề thi này.',
      );
      return;
    }
    if (_tab == 2) {
      context.push(
        '/courses/${widget.testId}/dictation?parts=${_dictationParts.join(',')}',
      );
      return;
    }
    final uri = _tab == 0
        ? '/exam/take/${widget.testId}?part=$_selectedPart'
        : '/exam/take/${widget.testId}';
    context.push(uri);
  }

  Future<void> _buyVip() async {
    if (ref.read(authControllerProvider).valueOrNull == null) {
      context.push('/login');
      return;
    }
    try {
      final checkout = await ref
          .read(authRepositoryProvider)
          .vipCheckout(widget.testId);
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
      if (mounted) AppFeedback.toast(context, 'Không tạo được thanh toán: $e');
    }
  }

  Widget _commentsTab(Map<String, dynamic>? user) {
    if (_commentsLoading)
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    if (_commentsError != null)
      return ErrorView(
        message: 'Không tải được bình luận.',
        onRetry: _loadComments,
      );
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
                  hintText: user == null ? 'Đăng nhập để tham gia thảo luận.' : 'Chia sẻ cảm nghĩ, câu hỏi hoặc kinh nghiệm giải đề của bạn...',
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
      AppFeedback.toast(context, 'Bình luận phải có từ 1 đến 2000 ký tự.');
      return;
    }
    setState(() => _posting = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .addExamComment(widget.testId, content);
      _commentController.clear();
      await _loadComments();
    } catch (e) {
      if (mounted) AppFeedback.toast(context, e.toString());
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
    final admin = user?['role'] == 'ROLE_ADMIN';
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
              if (owner || admin)
                PopupMenuButton<String>(
                  tooltip: 'Tùy chọn bình luận',
                  onSelected: (value) {
                    if (value == 'edit') _editComment(comment);
                    if (value == 'delete') _deleteComment(comment);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Sửa')),
                    PopupMenuItem(value: 'delete', child: Text('Xóa')),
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
            (comment['createdAt'] ?? '').toString(),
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
      AppFeedback.toast(context, 'Bình luận phải có từ 1 đến 2000 ký tự.');
      return;
    }
    try {
      await ref
          .read(authRepositoryProvider)
          .updateExamComment(comment['id'].toString(), content);
      setState(() => _editingId = null);
      await _loadComments();
    } catch (e) {
      if (mounted) AppFeedback.toast(context, e.toString());
    }
  }

  Future<void> _deleteComment(Map<String, dynamic> comment) async {
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'Xóa bình luận',
      message: 'Bạn có chắc muốn xóa bình luận này?',
      confirmLabel: 'Xóa',
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .deleteExamComment(comment['id'].toString());
      await _loadComments();
    } catch (e) {
      if (mounted) AppFeedback.toast(context, e.toString());
    }
  }

  Widget _historySection() {
    if (_historyLoading)
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    if (_historyError != null)
      return ErrorView(
        message: 'Không tải được lịch sử làm bài.',
        onRetry: _loadHistory,
      );
    if (_history.isEmpty)
      return _panel(
        const EmptyView(message: 'Chưa có kết quả làm bài cho đề này.'),
      );
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kết quả làm bài của bạn (${_history.length})',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const Divider(),
          for (final row in _history)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                '${row['score'] ?? row['correctCount'] ?? '—'} / ${row['totalQuestions'] ?? '—'} câu',
              ),
              subtitle: Text(
                'Nghe ${row['listeningScore'] ?? '—'}  ·  Đọc ${row['readingScore'] ?? '—'}  ·  ${(row['createdAt'] ?? row['submittedAt'] ?? row['testDate'] ?? '').toString()}',
              ),
              trailing: Text((row['scoreType'] ?? '').toString()),
            ),
        ],
      ),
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
