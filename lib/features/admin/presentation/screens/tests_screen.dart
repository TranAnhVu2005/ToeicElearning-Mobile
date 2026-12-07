import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/network_providers.dart';
import '../admin_shared.dart';

class AdminTestsScreen extends ConsumerStatefulWidget {
  const AdminTestsScreen({super.key});
  @override
  ConsumerState<AdminTestsScreen> createState() => _AdminTestsScreenState();
}

class _AdminTestsScreenState extends AdminScreenState<AdminTestsScreen> {
  final _search = TextEditingController();

  @override
  String get title => 'Quản lý đề thi';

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
      '/exam/admin/list',
      query: {
        'numberPage': page,
        'sizeOfPage': 20,
        'keyWord': keyword,
        'status': filter == 'ALL' ? null : filter,
      },
    );
    rows = adminList(response);
  });

  Future<void> _editMetadata(Map<String, dynamic> row) async {
    final id = adminId(row);
    if (id.isEmpty) return;
    final title = TextEditingController(text: '${row['titleTest'] ?? ''}');
    final cover = TextEditingController(text: '${row['coverImageUrl'] ?? ''}');
    final price = TextEditingController(text: '${row['vipPriceVnd'] ?? ''}');
    var isVip = row['isVip'] == true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Sửa metadata đề'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Tên đề')),
              TextField(controller: cover, decoration: const InputDecoration(labelText: 'Ảnh bìa URL')),
              SwitchListTile(title: const Text('Đề VIP'), value: isVip, onChanged: (value) => setDialogState(() => isVip = value)),
              if (isVip) TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Giá (VND)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Lưu')),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (saved == true) {
      final parsedPrice = int.tryParse(price.text.trim());
      if (isVip && parsedPrice == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng nhập giá VIP hợp lệ.')));
        return;
      }
      await runAction(
        () => ref.read(apiClientProvider).patch('/exam/update/$id/metadata', data: {
          'titleTest': title.text.trim(),
          'coverImageUrl': cover.text.trim().isEmpty ? null : cover.text.trim(),
          'clearCoverImage': cover.text.trim().isEmpty,
          'status': row['status'],
          'isVip': isVip,
          'vipPriceVnd': isVip ? parsedPrice : null,
        }),
      );
    }
    title.dispose();
    cover.dispose();
    price.dispose();
  }

  Future<void> _setStatus(Map<String, dynamic> row, {required bool publish}) async {
    final id = adminId(row);
    if (id.isEmpty) return;
    await runAction(
      () => ref.read(apiClientProvider).patch('/exam/$id/${publish ? 'publish' : 'draft'}'),
      success: publish ? 'Đã gửi yêu cầu xuất bản đề.' : 'Đã chuyển đề về bản nháp.',
    );
  }

  Future<void> _archive(Map<String, dynamic> row) async {
    final id = adminId(row);
    if (id.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa đề thi?'),
        content: const Text('Server sẽ lưu trữ đề nếu đề đã có lịch sử hoặc giao dịch liên quan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (confirmed == true) {
      await runAction(() => ref.read(apiClientProvider).delete('/exam/delete/$id'));
    }
  }

  @override
  List<Widget> buildContent(BuildContext context) => [
    TextField(controller: _search, decoration: const InputDecoration(labelText: 'Tìm đề thi')),
    DropdownButtonFormField<String>(
      initialValue: filter,
      decoration: const InputDecoration(labelText: 'Trạng thái'),
      items: const ['ALL', 'PUBLISHED', 'DRAFT'].map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
      onChanged: (value) => setState(() { filter = value ?? 'ALL'; page = 1; }),
    ),
    FilledButton(onPressed: () { keyword = _search.text.trim(); page = 1; load(); }, child: const Text('Tìm kiếm')),
    OutlinedButton.icon(
      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Schema CreateTestRequest chưa có trong hợp đồng API; chưa thể nhập bộ câu hỏi an toàn.')),
      ),
      icon: const Icon(Icons.info_outline),
      label: const Text('Thông tin tạo đề'),
    ),
    for (final row in rows)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ListTile(
              title: Text('${row['titleTest'] ?? 'Đề thi'}'),
              subtitle: Text('${row['status'] ?? ''} · ${row['isVip'] == true ? 'VIP' : 'Miễn phí'} · ${row['vipPriceVnd'] ?? 0} VND'),
            ),
            Wrap(spacing: 4, children: [
              TextButton(onPressed: () => _editMetadata(row), child: const Text('Sửa metadata')),
              if (row['status'] == 'DRAFT') TextButton(onPressed: () => _setStatus(row, publish: true), child: const Text('Xuất bản')),
              if (row['status'] == 'PUBLISHED') TextButton(onPressed: () => _setStatus(row, publish: false), child: const Text('Chuyển nháp')),
              TextButton(onPressed: () => _archive(row), child: const Text('Xóa')),
            ]),
          ]),
        ),
      ),
  ];
}
