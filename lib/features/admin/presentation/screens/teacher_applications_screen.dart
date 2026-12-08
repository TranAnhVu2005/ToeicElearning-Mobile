import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/network_providers.dart';
import '../../../../core/theme/editorial_colors.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../admin_shared.dart';

/// Màn hình Duyệt Hồ sơ Giáo viên (Admin):
/// - Lọc theo trạng thái, xem giới thiệu, thời gian nộp/duyệt và lý do từ chối.
/// - Phê duyệt (`approve` -> cấp `ROLE_TEACHER`) hoặc từ chối (`reject` bắt buộc nhập lý do).
class AdminTeacherApplicationsScreen extends ConsumerStatefulWidget {
  const AdminTeacherApplicationsScreen({super.key});

  @override
  ConsumerState<AdminTeacherApplicationsScreen> createState() =>
      _AdminTeacherApplicationsScreenState();
}

class _AdminTeacherApplicationsScreenState
    extends AdminScreenState<AdminTeacherApplicationsScreen> {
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
    final response = await ref
        .read(apiClientProvider)
        .get(
          '/admin/teacher-applications',
          query: {
            if (filter != 'ALL') 'status': filter,
            'page': page,
            'size': 20,
          },
        );
    applyPage(response);
  });

  Future<void> _review(
    Map<String, dynamic> row, {
    required bool approve,
  }) async {
    final id = adminId(row);
    if (id.isEmpty) return;
    if (!approve) {
      _reason.clear();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Từ chối hồ sơ'),
          content: TextField(
            controller: _reason,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Lý do từ chối (bắt buộc)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Từ chối'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      if (_reason.text.trim().isEmpty) {
        if (mounted) {
          AppFeedback.toast(
            context,
            'Vui lòng nhập lý do từ chối hồ sơ.',
            type: FeedbackType.warning,
          );
        }
        return;
      }
    } else {
      final confirmed = await AppFeedback.confirm(
        context,
        title: 'Duyệt hồ sơ?',
        message: 'Tài khoản sẽ được nâng quyền Giáo viên (ROLE_TEACHER).',
        confirmLabel: 'Duyệt',
      );
      if (confirmed != true) return;
    }

    final api = ref.read(apiClientProvider);
    await runAction(
      () => approve
          ? api.patch('/admin/teacher-applications/$id/approve')
          : api.patch(
              '/admin/teacher-applications/$id/reject',
              data: {'reason': _reason.text.trim()},
            ),
      success: approve ? 'Đã duyệt hồ sơ.' : 'Đã từ chối hồ sơ.',
    );
  }

  @override
  List<Widget> buildContent(BuildContext context) => [
    DropdownButtonFormField<String>(
      initialValue: filter,
      decoration: const InputDecoration(labelText: 'Trạng thái hồ sơ'),
      items: const [
        'ALL',
        'PENDING_PAYMENT',
        'PENDING_REVIEW',
        'APPROVED',
        'REJECTED',
      ].map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
      onChanged: (value) {
        filter = value ?? 'ALL';
        page = 1;
        load();
      },
    ),
    const SizedBox(height: 12),
    for (final row in rows)
      Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(3),
          side: const BorderSide(color: EditorialColors.lineLight),
        ),
        child: ListTile(
          title: Text(
            '${row['userName'] ?? 'Ứng viên'} (${row['userEmail'] ?? '—'})',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            'Trạng thái: ${row['status'] ?? ''}\n'
            'Nộp lúc: ${DateTimeUtils.formatDateTime(row['createdAt'])}\n'
            '${(row['statement'] ?? '').toString().isNotEmpty ? 'Giới thiệu: ${row['statement']}\n' : ''}'
            '${(row['rejectionReason'] ?? '').toString().isNotEmpty ? 'Lý do từ chối: ${row['rejectionReason']}' : ''}',
          ),
          isThreeLine: true,
          trailing: row['status'] == 'PENDING_REVIEW'
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Duyệt',
                      onPressed: () => _review(row, approve: true),
                      icon: const Icon(
                        Icons.check_circle_outline,
                        color: EditorialColors.success,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Từ chối',
                      onPressed: () => _review(row, approve: false),
                      icon: const Icon(
                        Icons.cancel_outlined,
                        color: EditorialColors.danger,
                      ),
                    ),
                  ],
                )
              : null,
        ),
      ),
  ];
}
