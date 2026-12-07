import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/network_providers.dart';
import '../../../auth/application/auth_controller.dart';
import '../admin_shared.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});
  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends AdminScreenState<AdminUsersScreen> {
  final _search = TextEditingController();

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
    final response = await ref.read(apiClientProvider).get(
      '/admin/users',
      query: {
        'numberPage': page,
        'sizeOfPage': 20,
        'keyWord': keyword,
        'sortBy': 'createdAt',
        'direction': 'DESC',
      },
    );
    rows = adminList(response);
  });

  Future<void> _toggleLock(Map<String, dynamic> user) async {
    final id = '${user['userId'] ?? user['id'] ?? ''}';
    final currentUser = ref.read(authControllerProvider).valueOrNull ?? {};
    if (id.isEmpty || id == '${currentUser['id'] ?? currentUser['userId'] ?? ''}') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể khóa tài khoản đang đăng nhập.')),
      );
      return;
    }
    final locked = user['isLocked'] == true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(locked ? 'Mở khóa tài khoản?' : 'Khóa tài khoản?'),
        content: Text('Bạn có muốn ${locked ? 'mở khóa' : 'khóa'} ${user['userName'] ?? user['userEmail'] ?? 'người dùng này'} không?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xác nhận')),
        ],
      ),
    );
    if (confirmed != true) return;
    await runAction(
      () => ref.read(apiClientProvider).patch(
        '/admin/changestatus',
        data: {'userId': id, 'isLocked': !locked},
      ),
      success: locked ? 'Đã mở khóa tài khoản.' : 'Đã khóa tài khoản.',
    );
  }

  @override
  List<Widget> buildContent(BuildContext context) => [
    Row(children: [
      Expanded(child: TextField(controller: _search, decoration: const InputDecoration(labelText: 'Tìm tên, email hoặc số điện thoại'))),
      const SizedBox(width: 8),
      FilledButton(onPressed: () { keyword = _search.text.trim(); page = 1; load(); }, child: const Text('Tìm')),
    ]),
    const SizedBox(height: 12),
    for (final user in rows)
      Card(
        child: ListTile(
          title: Text('${user['userName'] ?? 'Người dùng'}'),
          subtitle: Text('${user['userEmail'] ?? ''}\n${user['userNumberphone'] ?? ''} · ${user['role'] ?? ''}'),
          isThreeLine: true,
          trailing: TextButton(
            onPressed: () => _toggleLock(user),
            child: Text(user['isLocked'] == true ? 'Mở khóa' : 'Khóa'),
          ),
        ),
      ),
  ];
}
