import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/providers/network_providers.dart';
import '../admin_shared.dart';

class AdminPaymentsScreen extends ConsumerStatefulWidget {
  const AdminPaymentsScreen({super.key});
  @override
  ConsumerState<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends AdminScreenState<AdminPaymentsScreen> {
  final _search = TextEditingController();
  String _status = 'ALL';
  String _product = 'ALL';

  @override
  String get title => 'Quản lý giao dịch';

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
      '/admin/payments',
      query: {
        'status': _status == 'ALL' ? null : _status,
        'productType': _product == 'ALL' ? null : _product,
        'keyword': _search.text.trim(),
        'page': page,
        'size': 20,
      },
    );
    rows = adminList(response);
  });

  Future<void> _showDetails(Map<String, dynamic> row) async {
    final id = adminId(row);
    if (id.isEmpty) return;
    try {
      final detail = ApiClient.mapData(
        await ref.read(apiClientProvider).get('/admin/payments/$id'),
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Chi tiết đối soát'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final key in ['transactionReference', 'payosOrderCode', 'payosReference', 'payosCode', 'payosStatus', 'status', 'amountVnd'])
                  Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('$key: ${detail[key] ?? '—'}')),
              ],
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng'))],
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  List<Widget> buildContent(BuildContext context) => [
    TextField(controller: _search, decoration: const InputDecoration(labelText: 'Từ khóa giao dịch')),
    DropdownButtonFormField<String>(
      initialValue: _status,
      decoration: const InputDecoration(labelText: 'Trạng thái'),
      items: const ['ALL', 'PENDING', 'SUCCESS', 'FAILED', 'CANCELLED', 'EXPIRED'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
      onChanged: (value) => setState(() => _status = value ?? 'ALL'),
    ),
    DropdownButtonFormField<String>(
      initialValue: _product,
      decoration: const InputDecoration(labelText: 'Loại sản phẩm'),
      items: const ['ALL', 'TEST_VIP', 'TEACHER_APPLICATION'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
      onChanged: (value) => setState(() => _product = value ?? 'ALL'),
    ),
    FilledButton(onPressed: () { page = 1; load(); }, child: const Text('Tìm kiếm')),
    for (final row in rows)
      Card(
        child: ListTile(
          onTap: () => _showDetails(row),
          title: Text('${row['productNameSnapshot'] ?? row['productType'] ?? 'Giao dịch'} · ${row['status'] ?? ''}'),
          subtitle: Text('${row['transactionReference'] ?? adminId(row)}  •  ${row['amountVnd'] ?? row['amount'] ?? ''} VND'),
          trailing: const Icon(Icons.chevron_right),
        ),
      ),
  ];
}
