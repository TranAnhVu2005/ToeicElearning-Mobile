import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';

List<Map<String, dynamic>> adminList(dynamic value) {
  return ApiClient.listData(value);
}

String adminId(Map<String, dynamic> value) =>
    '${value['id'] ?? value['userId'] ?? value['paymentId'] ?? value['applicationId'] ?? value['testId'] ?? ''}';

abstract class AdminScreenState<T extends ConsumerStatefulWidget>
    extends ConsumerState<T> {
  bool loading = true;
  Object? error;
  List<Map<String, dynamic>> rows = [];
  Map<String, dynamic> summary = {};
  int page = 1;
  String filter = 'ALL';
  String keyword = '';

  String get title;
  Future<void> load();

  bool get isAdmin {
    final user = ref.read(authControllerProvider).valueOrNull ?? const {};
    final roles = '${user['roles'] ?? user['authorities'] ?? ''}';
    return user['role'] == 'ROLE_ADMIN' || roles.contains('ROLE_ADMIN');
  }

  Future<void> loadSafely(Future<void> Function() action) async {
    if (mounted) setState(() { loading = true; error = null; });
    if (!isAdmin) {
      if (mounted) setState(() => loading = false);
      return;
    }
    try {
      await action();
    } catch (exception) {
      error = exception;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: [
        IconButton(onPressed: load, icon: const Icon(Icons.refresh), tooltip: 'Làm mới'),
      ],
    ),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            adminNavigation(context),
            if (!isAdmin)
              const SizedBox(
                height: 220,
                child: ErrorView(
                  message: 'Chức năng này chỉ dành cho ROLE_ADMIN.',
                  onRetry: _ignoreAdminRetry,
                ),
              )
            else if (loading)
              const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (error != null)
              SizedBox(
                height: 220,
                child: ErrorView(message: 'Không tải được dữ liệu quản trị.', onRetry: load),
              )
            else ...[
              ...buildContent(context),
              if (rows.isEmpty && summary.isEmpty)
                const SizedBox(height: 220, child: EmptyView(message: 'Chưa có dữ liệu.')),
              if (rows.isNotEmpty) pagination(),
            ],
          ],
        ),
      ),
    ),
  );

  List<Widget> buildContent(BuildContext context) => [
    for (final item in summary.entries)
      Card(child: ListTile(title: Text(item.key), subtitle: Text('${item.value}'))),
    for (final row in rows)
      Card(
        child: ListTile(
          title: Text('${row['title'] ?? row['userName'] ?? row['productNameSnapshot'] ?? row['statement'] ?? 'Bản ghi ${adminId(row)}'}'),
          subtitle: Text(row.toString()),
        ),
      ),
  ];

  Widget pagination() => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      OutlinedButton(
        onPressed: page <= 1 ? null : () { page--; load(); },
        child: const Text('Trang trước'),
      ),
      Text('Trang $page'),
      OutlinedButton(
        onPressed: rows.length < 20 ? null : () { page++; load(); },
        child: const Text('Trang sau'),
      ),
    ],
  );

  Widget adminNavigation(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _link(context, 'Tổng quan', '/admin/dashboard'),
        _link(context, 'Người dùng', '/admin/users'),
        _link(context, 'Đề thi', '/admin/tests'),
        _link(context, 'Thanh toán', '/admin/payments'),
        _link(context, 'Hồ sơ giáo viên', '/admin/teacher-applications'),
      ],
    ),
  );

  Widget _link(BuildContext context, String label, String route) =>
      OutlinedButton(onPressed: () => context.go(route), child: Text(label));

  Future<void> runAction(Future<dynamic> Function() action, {String success = 'Đã cập nhật.'}) async {
    try {
      await action();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success)));
      await load();
    } catch (exception) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$exception')));
    }
  }
}

void _ignoreAdminRetry() {}
