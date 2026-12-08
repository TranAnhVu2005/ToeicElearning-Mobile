import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/theme/editorial_typography.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/role_utils.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/editorial_brand_app_bar.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';
import '../../payments/data/payments_repository.dart';
import '../../results/data/results_repository.dart';
import '../data/profile_repository.dart';

/// Màn hình Hồ sơ cá nhân:
/// - Tab 0 (`profile`): Thông tin cá nhân, avatar, nút đăng ký Giáo viên hoặc lối tắt Quản trị.
/// - Tab 1 (`security`): Đổi mật khẩu (local) hoặc Đặt mật khẩu lần đầu (Google-only).
/// - Tab 2 (`history`): Lịch sử làm bài (lọc theo Full Test / Luyện Part và theo đề thi, bấm xem chi tiết).
/// - Tab 3 (`payments`): Lịch sử giao dịch PayOS có phân trang chuẩn `ApiPage`.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.initialTab});

  final String? initialTab;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late int _tab;
  List<Map<String, dynamic>>? _rows;
  // Lưu danh sách đề từng làm để bộ lọc theo đề không bị mất lựa chọn sau khi lọc.
  final Map<String, String> _knownTestTitles = {};
  bool _loading = false;
  Object? _error;
  int _paymentPage = 1;
  int _paymentTotalPages = 1;
  bool _hasNextPaymentPage = false;
  String? _historyMode;
  String? _historyTestId;

  @override
  void initState() {
    super.initState();
    _tab = switch (widget.initialTab?.toLowerCase()) {
      'security' => 1,
      'history' => 2,
      'payments' => 3,
      _ => 0,
    };
    if (_tab >= 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(authControllerProvider).valueOrNull != null) {
          _loadList();
        }
      });
    }
  }

  Future<void> _loadList() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_tab == 2) {
        final historyRows = await ref
            .read(resultsRepositoryProvider)
            .history(testId: _historyTestId);
        for (final row in historyRows) {
          final id = row['testId']?.toString();
          if (id != null && id.isNotEmpty) {
            _knownTestTitles[id] = (row['titleTest'] ?? 'Đề thi $id')
                .toString();
          }
        }
        _rows = historyRows;
      } else {
        final pageData = await ref
            .read(paymentsRepositoryProvider)
            .history(page: _paymentPage);
        _rows = pageData.content;
        _paymentPage = pageData.pageNumber;
        _paymentTotalPages = pageData.totalPages;
        _hasNextPaymentPage = !pageData.isLast;
      }
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.valueOrNull;
    final streak = user == null
        ? null
        : (user['currentStreak'] as num?)?.toInt() ?? 0;
    return Scaffold(
      appBar: EditorialBrandAppBar(
        title: 'Cá nhân',
        streakDays: streak,
      ),
      body: SafeArea(
        child: auth.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorView(
            message: 'Không thể tải phiên đăng nhập.',
            onRetry: () => ref.read(authControllerProvider.notifier).restore(),
          ),
          data: (user) => user == null
              ? _signedOut(context)
              : RefreshIndicator(
                  onRefresh: () async {
                    if (_tab >= 2) {
                      await _loadList();
                    } else {
                      await ref
                          .read(authControllerProvider.notifier)
                          .refreshProfile();
                    }
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                    children: [
                      _streak(user),
                      const SizedBox(height: 16),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var i = 0; i < 4; i++)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    const [
                                      'Hồ sơ',
                                      'Bảo mật',
                                      'Lịch sử làm bài',
                                      'Lịch sử thanh toán',
                                    ][i],
                                  ),
                                  selected: _tab == i,
                                  onSelected: (_) async {
                                    setState(() {
                                      _tab = i;
                                      _rows = null;
                                      _error = null;
                                    });
                                    if (i >= 2) await _loadList();
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_tab == 0 &&
                          RoleUtils.extractRole(user) == 'ROLE_USER') ...[
                        SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                context.push('/teacher/application'),
                            icon: const Icon(Icons.school_outlined),
                            label: const Text('Đăng ký Giáo viên'),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_tab == 0 && RoleUtils.isTeacher(user)) ...[
                        SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () => context.go('/classrooms'),
                            icon: const Icon(Icons.groups_outlined),
                            label: const Text('Lớp học của tôi'),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_tab == 0 && RoleUtils.isAdmin(user)) ...[
                        for (final item in const [
                          ('Tổng quan quản trị', '/admin/dashboard'),
                          ('Quản lý người dùng', '/admin/users'),
                          ('Quản lý đề thi', '/admin/tests'),
                          ('Giao dịch PayOS', '/admin/payments'),
                          ('Hồ sơ Giáo viên', '/admin/teacher-applications'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: () => context.push(item.$2),
                                icon: const Icon(
                                  Icons.admin_panel_settings_outlined,
                                ),
                                label: Text(item.$1),
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                      ],
                      if (_tab == 0) _ProfileForm(user: user),
                      if (_tab == 1) _SecurityForm(user: user),
                      if (_tab == 2) _examHistoryTab(),
                      if (_tab == 3) _paymentHistoryTab(),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () => context.push('/contact'),
                          child: const Text('Liên hệ hỗ trợ'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () async {
                            await ref
                                .read(authControllerProvider.notifier)
                                .signOut();
                            if (context.mounted) context.go('/login');
                          },
                          child: const Text('Đăng xuất'),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _signedOut(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [
      const SizedBox(height: 60),
      const EmptyView(message: 'Đăng nhập để xem hồ sơ cá nhân.'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => context.go('/login'),
            child: const Text('Đăng nhập'),
          ),
        ),
      ),
      SizedBox(
        height: 48,
        child: TextButton(
          onPressed: () => context.go('/register'),
          child: const Text('Đăng ký ngay'),
        ),
      ),
    ],
  );

  Widget _streak(Map<String, dynamic> user) {
    final roleLabel = switch (RoleUtils.extractRole(user)) {
      'ROLE_ADMIN' => 'Quản trị viên',
      'ROLE_TEACHER' => 'Giáo viên',
      _ => 'Học viên',
    };
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: const BorderSide(color: EditorialColors.lineLight),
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
                    '${user['userName'] ?? 'Tài khoản'}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: EditorialColors.accentSoft,
                    border: Border.all(color: EditorialColors.accent),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    roleLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: EditorialColors.accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                _metric('Streak hiện tại', '${user['currentStreak'] ?? 0} ngày'),
                _metric('Kỷ lục', '${user['highestStreak'] ?? 0} ngày'),
                _metric('Điểm cao nhất', '${user['totalScore'] ?? 0}'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          fontFeatures: EditorialTypography.tabularFigures,
        ),
      ),
      Text(
        label,
        style: const TextStyle(fontSize: 13, color: EditorialColors.muted),
      ),
    ],
  );

  bool _isFullTestRow(Map<String, dynamic> row) {
    final scoreType = (row['scoreType'] ?? '').toString();
    final total = (row['totalQuestions'] as num?)?.toInt() ?? 0;
    final partName = (row['partName'] ?? '').toString().toLowerCase();
    return scoreType == 'ESTIMATED_SCALED' ||
        total == 200 ||
        partName.contains('full');
  }

  Widget _examHistoryTab() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return ErrorView(
        message: parseApiError(
          _error!,
          fallback: 'Không tải được lịch sử làm bài.',
        ),
        onRetry: _loadList,
      );
    }
    final rows = _rows;
    if (rows == null) {
      return Center(
        child: OutlinedButton(
          onPressed: _loadList,
          child: const Text('Tải dữ liệu'),
        ),
      );
    }

    final visibleRows = rows.where((row) {
      final isFull = _isFullTestRow(row);
      if (_historyMode == 'FULL') return isFull;
      if (_historyMode == 'PART') return !isFull;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String?>(
          initialValue: _historyMode,
          decoration: const InputDecoration(labelText: 'Chế độ làm bài'),
          items: const [
            DropdownMenuItem(value: null, child: Text('Tất cả')),
            DropdownMenuItem(value: 'FULL', child: Text('Full Test')),
            DropdownMenuItem(value: 'PART', child: Text('Luyện Part')),
          ],
          onChanged: (value) => setState(() => _historyMode = value),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String?>(
          initialValue: _historyTestId,
          decoration: const InputDecoration(labelText: 'Lọc theo đề thi'),
          items: [
            const DropdownMenuItem(value: null, child: Text('Tất cả đề thi')),
            for (final entry in _knownTestTitles.entries)
              DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) {
            setState(() {
              _historyTestId = value;
              _rows = null;
            });
            _loadList();
          },
        ),
        const SizedBox(height: 12),
        if (visibleRows.isEmpty)
          const EmptyView(message: 'Chưa có lượt làm bài nào phù hợp.')
        else
          for (final row in visibleRows) _ExamHistoryCard(row: row),
      ],
    );
  }

  Widget _paymentHistoryTab() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return ErrorView(
        message: parseApiError(
          _error!,
          fallback: 'Không tải được lịch sử thanh toán.',
        ),
        onRetry: _loadList,
      );
    }
    final rows = _rows;
    if (rows == null) {
      return Center(
        child: OutlinedButton(
          onPressed: _loadList,
          child: const Text('Tải dữ liệu'),
        ),
      );
    }
    if (rows.isEmpty) {
      return const EmptyView(message: 'Bạn chưa có giao dịch thanh toán nào.');
    }

    return Column(
      children: [
        for (final row in rows) _PaymentHistoryCard(row: row),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: _paymentPage <= 1 || _loading
                    ? null
                    : () {
                        setState(() => _paymentPage--);
                        _loadList();
                      },
                child: const Text('Trước'),
              ),
            ),
            Text('Trang $_paymentPage / $_paymentTotalPages'),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: !_hasNextPaymentPage || _loading
                    ? null
                    : () {
                        setState(() => _paymentPage++);
                        _loadList();
                      },
                child: const Text('Tiếp'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ExamHistoryCard extends StatelessWidget {
  const _ExamHistoryCard({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final resultId = row['id']?.toString() ?? '';
    final testId = row['testId']?.toString() ?? '';
    final scoreType = (row['scoreType'] ?? '').toString();
    final isScaled = scoreType == 'ESTIMATED_SCALED';
    final score = row['score'] ?? 0;
    final totalQ = row['totalQuestions'] ?? 0;
    final lc = row['listeningScore'];
    final rc = row['readingScore'];
    final dateText = DateTimeUtils.formatDateTime(row['createdAt']);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: const BorderSide(color: EditorialColors.lineLight),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        title: Text(
          (row['titleTest'] ?? 'Đề thi TOEIC').toString(),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              '${row['partName'] ?? (isScaled ? 'Full Test' : 'Luyện tập')} · $dateText',
              style: const TextStyle(
                fontSize: 12,
                color: EditorialColors.muted,
              ),
            ),
            if (isScaled && lc != null && rc != null)
              Text(
                'Nghe: $lc · Đọc: $rc (Ước tính)',
                style: const TextStyle(
                  fontSize: 12,
                  color: EditorialColors.muted,
                  fontFeatures: EditorialTypography.tabularFigures,
                ),
              ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              isScaled ? '$score / 990' : '$score / $totalQ câu',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: EditorialColors.accent,
                fontFeatures: EditorialTypography.tabularFigures,
              ),
            ),
            const Icon(Icons.chevron_right, size: 18),
          ],
        ),
        onTap: resultId.isEmpty
            ? null
            : () => context.push(
                '/results/$resultId${testId.isEmpty ? '' : '?testId=$testId'}',
              ),
      ),
    );
  }
}

class _PaymentHistoryCard extends StatelessWidget {
  const _PaymentHistoryCard({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final status = (row['status'] ?? 'PENDING').toString().toUpperCase();
    final (Color badgeColor, String statusLabel) = switch (status) {
      'SUCCESS' => (EditorialColors.success, 'Thành công'),
      'FAILED' => (EditorialColors.danger, 'Thất bại'),
      'CANCELLED' => (EditorialColors.muted, 'Đã hủy'),
      'EXPIRED' => (EditorialColors.warning, 'Hết hạn'),
      _ => (EditorialColors.accent, 'Đang chờ'),
    };
    final orderCode = (row['payosOrderCode'] ?? row['transactionReference'] ?? '')
        .toString();

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: const BorderSide(color: EditorialColors.lineLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    (row['productNameSnapshot'] ??
                            row['productName'] ??
                            'Giao dịch PayOS')
                        .toString(),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  DateTimeUtils.formatVnd(row['amount'] ?? row['amountVnd']),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: EditorialColors.primary,
                    fontFeatures: EditorialTypography.tabularFigures,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (orderCode.isNotEmpty)
                  Text(
                    'Mã đơn: $orderCode',
                    style: EditorialTypography.technical(fontSize: 12),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: badgeColor),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 12,
                      color: badgeColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Thời gian: ${DateTimeUtils.formatDateTime(row['paidAt'] ?? row['createdAt'])}',
              style: const TextStyle(
                fontSize: 12,
                color: EditorialColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.user});
  final Map<String, dynamic> user;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _name = TextEditingController(
    text: '${widget.user['userName'] ?? ''}',
  );
  late final _email = TextEditingController(
    text: '${widget.user['userEmail'] ?? ''}',
  );
  late final _phone = TextEditingController(
    text: '${widget.user['userNumberphone'] ?? ''}',
  );
  String? _image;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final bytes = await file.length();
    final ext = file.path.toLowerCase();
    if (bytes > 5 * 1024 * 1024 ||
        !(ext.endsWith('.jpg') ||
            ext.endsWith('.jpeg') ||
            ext.endsWith('.png'))) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Chỉ nhận ảnh JPEG/PNG tối đa 5 MiB.',
          type: FeedbackType.warning,
        );
      }
      return;
    }
    setState(() => _image = file.path);
  }

  Future<void> _save() async {
    final phoneText = _phone.text.trim();
    if (_name.text.trim().isEmpty ||
        !Validators.email.hasMatch(_email.text.trim()) ||
        (phoneText.isNotEmpty && !Validators.phone.hasMatch(phoneText))) {
      AppFeedback.toast(
        context,
        'Vui lòng kiểm tra lại họ tên, email và số điện thoại (10 chữ số, bắt đầu bằng 0).',
        type: FeedbackType.warning,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final updated = await ref
          .read(profileRepositoryProvider)
          .update(
            name: _name.text.trim(),
            email: _email.text.trim(),
            phone: phoneText,
            imagePath: _image,
          );
      await ref.read(authControllerProvider.notifier).setProfile(updated);
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã lưu thay đổi hồ sơ.',
          type: FeedbackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(context, parseApiError(e), type: FeedbackType.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatarUrl = (widget.user['userAvatar'] ?? '').toString().trim();
    final displayName = (widget.user['userName'] ?? 'U').toString().trim();
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Column(
            children: [
              if (_image != null)
                CircleAvatar(
                  radius: 40,
                  backgroundImage: FileImage(File(_image!)),
                )
              else if (avatarUrl.isNotEmpty)
                CircleAvatar(
                  radius: 40,
                  backgroundImage: NetworkImage(avatarUrl),
                  onBackgroundImageError: (_, _) {},
                )
              else
                CircleAvatar(
                  radius: 40,
                  backgroundColor: EditorialColors.accentSoft,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: EditorialColors.accent,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: _pickImage,
                  child: const Text('Chọn ảnh đại diện'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Họ và tên'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Số điện thoại (tùy chọn với tài khoản Google)',
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Lưu thay đổi'),
          ),
        ),
      ],
    );
  }
}

class _SecurityForm extends ConsumerStatefulWidget {
  const _SecurityForm({required this.user});
  final Map<String, dynamic> user;

  @override
  ConsumerState<_SecurityForm> createState() => _SecurityFormState();
}

class _SecurityFormState extends ConsumerState<_SecurityForm> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _showOld = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _busy = false;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final hasLocal = widget.user['hasLocalPassword'] == true;
    final canSetLocal = widget.user['canSetLocalPassword'] == true;

    if (Validators.password(_new.text) != null ||
        _new.text != _confirm.text ||
        (hasLocal && _old.text.isEmpty)) {
      AppFeedback.toast(
        context,
        _new.text != _confirm.text
            ? 'Mật khẩu xác nhận không khớp.'
            : 'Vui lòng kiểm tra mật khẩu (6–100 ký tự).',
        type: FeedbackType.warning,
      );
      return;
    }
    if (hasLocal && _old.text == _new.text) {
      AppFeedback.toast(
        context,
        'Mật khẩu mới phải khác mật khẩu hiện tại.',
        type: FeedbackType.warning,
      );
      return;
    }

    setState(() => _busy = true);
    try {
      if (hasLocal) {
        await ref
            .read(profileRepositoryProvider)
            .changePassword(_old.text, _new.text);
      } else if (canSetLocal) {
        final clientId = Env.googleServerClientId;
        final account = await GoogleSignIn(
          serverClientId: clientId.isEmpty ? null : clientId,
        ).signIn();
        if (account == null) {
          return;
        }
        final token = (await account.authentication).idToken;
        if (token == null || token.isEmpty) {
          throw StateError('Không lấy được Google idToken để xác minh.');
        }
        await ref.read(profileRepositoryProvider).setPassword(token, _new.text);
      } else {
        if (mounted) {
          AppFeedback.toast(
            context,
            'Tài khoản này không hỗ trợ đặt mật khẩu cục bộ.',
            type: FeedbackType.warning,
          );
        }
        return;
      }
      await ref.read(authControllerProvider.notifier).signOut();
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã cập nhật mật khẩu. Vui lòng đăng nhập lại.',
          type: FeedbackType.success,
        );
        context.go('/login');
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(context, parseApiError(e), type: FeedbackType.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasLocal = widget.user['hasLocalPassword'] == true;
    final canSetLocal = widget.user['canSetLocalPassword'] == true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!hasLocal && canSetLocal)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EditorialColors.accentSoft,
              border: Border.all(color: EditorialColors.accent),
              borderRadius: BorderRadius.circular(3),
            ),
            child: const Text(
              'Tài khoản của bạn đăng nhập bằng Google. Bạn có thể đặt mật khẩu cục bộ (sẽ cần xác minh lại bằng Google) và đăng nhập lại sau khi hoàn tất.',
            ),
          ),
        if (hasLocal) ...[
          TextField(
            controller: _old,
            obscureText: !_showOld,
            decoration: InputDecoration(
              labelText: 'Mật khẩu hiện tại',
              suffixIcon: IconButton(
                tooltip: _showOld ? 'Ẩn mật khẩu' : 'Hiện mật khẩu',
                onPressed: () => setState(() => _showOld = !_showOld),
                icon: Icon(_showOld ? Icons.visibility_off : Icons.visibility),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _new,
          maxLength: 100,
          obscureText: !_showNew,
          decoration: InputDecoration(
            labelText: 'Mật khẩu mới',
            suffixIcon: IconButton(
              tooltip: _showNew ? 'Ẩn mật khẩu' : 'Hiện mật khẩu',
              onPressed: () => setState(() => _showNew = !_showNew),
              icon: Icon(_showNew ? Icons.visibility_off : Icons.visibility),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _confirm,
          obscureText: !_showConfirm,
          decoration: InputDecoration(
            labelText: 'Xác nhận mật khẩu',
            suffixIcon: IconButton(
              tooltip: _showConfirm ? 'Ẩn mật khẩu' : 'Hiện mật khẩu',
              onPressed: () => setState(() => _showConfirm = !_showConfirm),
              icon: Icon(
                _showConfirm ? Icons.visibility_off : Icons.visibility,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(hasLocal ? 'Đổi mật khẩu' : 'Đặt mật khẩu'),
          ),
        ),
      ],
    );
  }
}
