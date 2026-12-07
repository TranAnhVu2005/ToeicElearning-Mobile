import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/network_providers.dart';
import '../admin_shared.dart';

class AdminTeacherApplicationsScreen extends ConsumerStatefulWidget {
  const AdminTeacherApplicationsScreen({super.key});
  @override
  ConsumerState<AdminTeacherApplicationsScreen> createState() => _AdminTeacherApplicationsScreenState();
}

class _AdminTeacherApplicationsScreenState extends AdminScreenState<AdminTeacherApplicationsScreen> {
  final _reason = TextEditingController();

  @override
  String get title => 'Duyệt hồ sơ giáo viên';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Future<void> load() => loadSafely(() async {
    final response = await ref.read(apiClientProvider).get(
      '/admin/teacher-applications',
      query: {
        'status': filter == 'ALL' ? null : filter,
        'page': page,
        'size': 20,
      },
    );
    rows = adminList(response);
  });

  Future<void> _review(Map<String, dynamic> row, {required bool approve}) async {
    final id = adminId(row);
    if (id.isEmpty) return;
    if (!approve) {
      _reason.clear();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Từ chối hồ sơ'),
          content: TextField(controller: _reason, maxLines: 3, decoration: const InputDecoration(labelText: 'Lý do từ chối')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Từ chối')),
          ],
        ),
      );
      if (confirmed != true || _reason.text.trim().isEmpty) return;
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Duyệt hồ sơ?'),
          content: const Text('Tài khoản sẽ được nâng quyền Giáo viên.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Duyệt')),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    final api = ref.read(apiClientProvider);
    await runAction(
      () => approve
          ? api.patch('/admin/teacher-applications/$id/approve')
          : api.patch('/admin/teacher-applications/$id/reject', data: {'reason': _reason.text.trim()}),
      success: approve ? 'Đã duyệt hồ sơ.' : 'Đã từ chối hồ sơ.',
    );
  }

  @override
  List<Widget> buildContent(BuildContext context) => [
    DropdownButtonFormField<String>(
      initialValue: filter,
      decoration: const InputDecoration(labelText: 'Trạng thái hồ sơ'),
      items: const ['ALL', 'PENDING_PAYMENT', 'PENDING_REVIEW', 'APPROVED', 'REJECTED'].map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
      onChanged: (value) { filter = value ?? 'ALL'; page = 1; load(); },
    ),
    for (final row in rows)
      Card(
        child: ListTile(
          title: Text('${row['userName'] ?? row['userEmail'] ?? 'Hồ sơ giáo viên'}'),
          subtitle: Text('${row['status'] ?? ''}\n${row['statement'] ?? ''}\n${row['rejectionReason'] ?? ''}'),
          isThreeLine: true,
          trailing: row['status'] == 'PENDING_REVIEW'
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(tooltip: 'Duyệt', onPressed: () => _review(row, approve: true), icon: const Icon(Icons.check_circle_outline)),
                  IconButton(tooltip: 'Từ chối', onPressed: () => _review(row, approve: false), icon: const Icon(Icons.cancel_outlined)),
                ])
              : null,
        ),
      ),
  ];
}
