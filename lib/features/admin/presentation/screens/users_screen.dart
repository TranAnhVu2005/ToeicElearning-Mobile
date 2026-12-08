import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/network_providers.dart';
import '../../../../core/theme/editorial_colors.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../auth/application/auth_controller.dart';
import '../admin_shared.dart';

/// Màn hình Quản lý Người dùng (Admin): tìm kiếm, sắp xếp, phân trang và khóa/mở khóa tài khoản.
class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends AdminScreenState<AdminUsersScreen> {
  final _search = TextEditingController();
  String _sortBy = 'createdAt';
  String _direction = 'DESC';

  @override
  String get title => 'Quản lý người dùng';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Future<void> load() => loadSafely(() async {
    final response = await ref
        .read(apiClientProvider)
        .get(
          '/admin/users',
          query: {
            'numberPage': page,
            'sizeOfPage': 20,
            'keyWord': keyword,
            'sortBy': _sortBy,
            'direction': _direction,
          },
        );
    applyPage(response);
  });

  Future<void> _toggleLock(Map<String, dynamic> user) async {
    final id = '${user['userId'] ?? user['id'] ?? ''}';
    final currentUser = ref.read(authControllerProvider).valueOrNull ?? {};
    if (id.isEmpty ||
        id == '${currentUser['id'] ?? currentUser['userId'] ?? ''}') {
      AppFeedback.toast(
        context,
        'Không thể khóa tài khoản đang đăng nhập.',
        type: FeedbackType.warning,
      );
      return;
    }
    final locked = user['isLocked'] == true;
    final confirmed = await AppFeedback.confirm(
      context,
      title: locked ? 'Mở khóa tài khoản?' : 'Khóa tài khoản?',
      message:
          'Bạn có muốn ${locked ? 'mở khóa' : 'khóa'} ${user['userName'] ?? user['userEmail'] ?? 'người dùng này'} không?',
      confirmLabel: locked ? 'Mở khóa' : 'Khóa',
      destructive: !locked,
    );
    if (confirmed != true) return;
    await runAction(
      () => ref
          .read(apiClientProvider)
          .patch(
            '/admin/changestatus',
            data: {'userId': id, 'isLocked': !locked},
          ),
      success: locked ? 'Đã mở khóa tài khoản.' : 'Đã khóa tài khoản.',
    );
  }

  @override
  List<Widget> buildContent(BuildContext context) => [
    Row(
      children: [
        Expanded(
          child: TextField(
            controller: _search,
            onSubmitted: (_) {
              keyword = _search.text.trim();
              page = 1;
              load();
            },
            decoration: const InputDecoration(
              labelText: 'Tìm tên, email hoặc số điện thoại',
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () {
              keyword = _search.text.trim();
              page = 1;
              load();
            },
            child: const Text('Tìm'),
          ),
        ),
      ],
    ),
    const SizedBox(height: 8),
    DropdownButtonFormField<String>(
      initialValue: '$_sortBy:$_direction',
      decoration: const InputDecoration(labelText: 'Sắp xếp', isDense: true),
      items: const [
        DropdownMenuItem(value: 'createdAt:DESC', child: Text('Mới nhất')),
        DropdownMenuItem(value: 'createdAt:ASC', child: Text('Cũ nhất')),
        DropdownMenuItem(value: 'userName:ASC', child: Text('Tên A - Z')),
        DropdownMenuItem(value: 'isLocked:DESC', child: Text('Đang khóa trước')),
      ],
      onChanged: (value) {
        if (value == null) return;
        final parts = value.split(':');
        _sortBy = parts[0];
        _direction = parts[1];
        page = 1;
        load();
      },
    ),
    const SizedBox(height: 12),
    for (final user in rows) _userCard(user),
  ];

  Widget _userCard(Map<String, dynamic> user) {
    final locked = user['isLocked'] == true;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: BorderSide(
          color: locked ? EditorialColors.danger : EditorialColors.lineLight,
        ),
      ),
      child: ListTile(
        title: Row(
          children: [
            Expanded(
              child: Text(
                '${user['userName'] ?? 'Người dùng'}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                border: Border.all(
                  color: locked
                      ? EditorialColors.danger
                      : EditorialColors.success,
                ),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                locked ? 'Đã khóa' : 'Hoạt động',
                style: TextStyle(
                  fontSize: 11,
                  color: locked
                      ? EditorialColors.danger
                      : EditorialColors.success,
                ),
              ),
            ),
          ],
        ),
        subtitle: Text(
          '${user['userEmail'] ?? ''}\n${user['userNumberphone'] ?? 'Chưa có SĐT'} · ${user['role'] ?? ''}',
        ),
        isThreeLine: true,
        trailing: TextButton(
          onPressed: () => _toggleLock(user),
          child: Text(locked ? 'Mở khóa' : 'Khóa'),
        ),
      ),
    );
  }
}
