import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/providers/network_providers.dart';
import '../admin_shared.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends AdminScreenState<AdminDashboardScreen> {
  @override
  String get title => 'Tổng quan quản trị';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() => loadSafely(() async {
    final api = ref.read(apiClientProvider);
    final responses = await Future.wait([
      api.get('/admin/metrics/overview'),
      api.get('/admin/metrics/tests'),
      api.get('/admin/metrics/activity'),
      api.get('/admin/metrics/activity/monthly', query: {'months': 6}),
      api.get('/admin/audit-events', query: {'page': 1, 'size': 20}),
    ]);
    summary = ApiClient.mapData(responses[0]);
    rows = adminList(responses[4]);
  });

  @override
  List<Widget> buildContent(BuildContext context) => [
    for (final entry in summary.entries)
      Card(child: ListTile(title: Text(entry.key), subtitle: Text('${entry.value}'))),
    const Padding(
      padding: EdgeInsets.only(top: 20, bottom: 8),
      child: Text('Nhật ký quản trị', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
    ),
    for (final row in rows)
      Card(child: ListTile(title: Text('${row['action'] ?? row['eventType'] ?? 'Thao tác'}'), subtitle: Text(row.toString()))),
  ];
}
