import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/providers/network_providers.dart';
import '../../../../core/theme/editorial_colors.dart';
import '../../../../core/utils/error_utils.dart';
import '../../../../core/utils/role_utils.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../auth/application/auth_controller.dart';

/// Màn hình Danh sách Lớp học:
/// - Học viên/Giáo viên xem danh sách lớp của mình (hiển thị màu chủ đề & ảnh bìa).
/// - Tham gia lớp bằng mã mời (`Class Code`) hoặc qua đường dẫn `?joinCode=...` (có xác nhận).
/// - Giáo viên (`ROLE_TEACHER`) có nút tạo lớp mới.
class ClassroomsScreen extends ConsumerStatefulWidget {
  const ClassroomsScreen({super.key, this.joinCode});
  final String? joinCode;

  @override
  ConsumerState<ClassroomsScreen> createState() => _ClassroomsScreenState();
}

class _ClassroomsScreenState extends ConsumerState<ClassroomsScreen> {
  List<Map<String, dynamic>> _classes = [];
  bool _loading = true;
  Object? _error;
  final _join = TextEditingController();

  @override
  void initState() {
    super.initState();
    _join.text = widget.joinCode ?? '';
    _load();
    if (_join.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _confirmAutoJoin());
    }
  }

  @override
  void dispose() {
    _join.dispose();
    super.dispose();
  }

  Future<void> _confirmAutoJoin() async {
    final code = _join.text.trim();
    if (code.isEmpty || !mounted) return;
    final ok = await AppFeedback.confirm(
      context,
      title: 'Tham gia lớp học',
      message: 'Bạn có muốn gửi yêu cầu tham gia lớp với mã "$code" không?',
      confirmLabel: 'Tham gia',
    );
    if (ok == true) {
      await _joinClass();
    }
  }

  Future<void> _load() async {
    final user = ref.read(authControllerProvider).valueOrNull;
    if (RoleUtils.isAdmin(user)) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _classes = ApiClient.listData(
        await ref.read(apiClientProvider).get('/classrooms/mine'),
      );
    } catch (error) {
      _error = error;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _joinClass() async {
    final code = _join.text.trim();
    if (code.isEmpty) {
      AppFeedback.toast(
        context,
        'Vui lòng nhập mã lớp.',
        type: FeedbackType.warning,
      );
      return;
    }
    try {
      await ref
          .read(apiClientProvider)
          .post('/classrooms/join', data: {'classCode': code});
      _join.clear();
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã gửi yêu cầu tham gia lớp học.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (error) {
      if (mounted) {
        AppFeedback.toast(
          context,
          parseApiError(error, fallback: 'Không thể tham gia lớp.'),
          type: FeedbackType.error,
        );
      }
    }
  }

  Future<void> _createClass() async {
    final name = TextEditingController();
    final description = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tạo lớp học mới'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Tên lớp'),
            ),
            TextField(
              controller: description,
              maxLength: 2000,
              decoration: const InputDecoration(labelText: 'Mô tả (tùy chọn)'),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tạo lớp'),
          ),
        ],
      ),
    );
    final className = name.text.trim();
    final classDesc = description.text.trim();
    name.dispose();
    description.dispose();

    if (ok != true) return;
    if (className.isEmpty) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Tên lớp học không được để trống.',
          type: FeedbackType.warning,
        );
      }
      return;
    }

    try {
      await ref
          .read(apiClientProvider)
          .post(
            '/classrooms',
            data: {'className': className, 'description': classDesc},
          );
      if (mounted) {
        AppFeedback.toast(
          context,
          'Đã tạo lớp học mới.',
          type: FeedbackType.success,
        );
      }
      await _load();
    } catch (error) {
      if (mounted) {
        AppFeedback.toast(
          context,
          parseApiError(error, fallback: 'Không thể tạo lớp học.'),
          type: FeedbackType.error,
        );
      }
    }
  }

  Color _parseThemeColor(String? hex) {
    if (hex == null || hex.isEmpty) return EditorialColors.accent;
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return EditorialColors.accent;
  }

  String _memberStatusLabel(String status) => switch (status.toUpperCase()) {
    'APPROVED' => 'Đã tham gia',
    'PENDING' => 'Chờ giáo viên duyệt',
    'BLOCKED' => 'Đã bị chặn',
    'REMOVED' => 'Đã rời lớp',
    _ => status,
  };

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final isAdmin = RoleUtils.isAdmin(user);
    final isTeacher = RoleUtils.isTeacher(user);
    final isStudent = RoleUtils.extractRole(user) == 'ROLE_USER';

    if (isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Lớp học')),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const EmptyView(
                    message:
                        'Tài khoản Quản trị viên không tham gia hoặc tạo lớp học. Vui lòng dùng khu vực Quản trị.',
                    icon: Icons.admin_panel_settings_outlined,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: () => context.go('/admin/dashboard'),
                      child: const Text('Đi tới Quản trị'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Lớp học')),
      floatingActionButton: isTeacher
          ? FloatingActionButton.extended(
              onPressed: _createClass,
              icon: const Icon(Icons.add),
              label: const Text('Tạo lớp'),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (isStudent) ...[
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(3),
                    side: const BorderSide(color: EditorialColors.line),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Tham gia lớp học',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _join,
                          decoration: const InputDecoration(
                            labelText: 'Mã lớp (Class Code)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            onPressed: _joinClass,
                            child: const Text('Gửi yêu cầu tham gia'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                SizedBox(
                  height: 240,
                  child: ErrorView(
                    message: parseApiError(
                      _error!,
                      fallback: 'Không tải được danh sách lớp học.',
                    ),
                    onRetry: _load,
                  ),
                )
              else if (_classes.isEmpty)
                const SizedBox(
                  height: 240,
                  child: EmptyView(message: 'Bạn chưa có lớp học nào.'),
                )
              else
                for (final item in _classes) _classroomCard(item),
            ],
          ),
        ),
      ),
    );
  }

  Widget _classroomCard(Map<String, dynamic> item) {
    final classId = (item['id'] ?? '').toString();
    final className = (item['className'] ?? 'Lớp học').toString();
    final teacherName = (item['teacherName'] ?? '').toString();
    final status = (item['memberStatus'] ?? 'APPROVED')
        .toString()
        .toUpperCase();
    final isOwner = item['owner'] == true || item['isOwner'] == true;
    final themeColor = _parseThemeColor(item['themeColor']?.toString());
    final canOpen = isOwner || status == 'APPROVED';

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: BorderSide(color: themeColor, width: 1.5),
      ),
      child: ListTile(
        minVerticalPadding: 12,
        leading: CircleAvatar(
          backgroundColor: themeColor.withValues(alpha: .15),
          child: Icon(Icons.school_outlined, color: themeColor),
        ),
        title: Text(
          className,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${teacherName.isEmpty ? '' : 'GV: $teacherName\n'}${isOwner ? 'Chủ nhiệm lớp' : _memberStatusLabel(status)}',
        ),
        isThreeLine: teacherName.isNotEmpty,
        trailing: Icon(
          canOpen ? Icons.chevron_right : Icons.lock_outline,
          color: canOpen ? EditorialColors.primary : EditorialColors.muted,
        ),
        onTap: () {
          if (!canOpen) {
            AppFeedback.toast(
              context,
              status == 'PENDING'
                  ? 'Yêu cầu vào lớp đang chờ giáo viên duyệt.'
                  : 'Bạn hiện không thể truy cập lớp học này.',
              type: FeedbackType.warning,
            );
            return;
          }
          context.push('/classrooms/$classId', extra: item);
        },
      ),
    );
  }
}
