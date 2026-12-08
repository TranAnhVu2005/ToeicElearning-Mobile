import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/providers/network_providers.dart';
import '../../../../core/theme/editorial_colors.dart';
import '../../../../core/theme/editorial_typography.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/utils/error_utils.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../admin_shared.dart';

/// Màn hình Quản lý Giao dịch PayOS (Admin):
/// - Lọc theo từ khóa, trạng thái, loại sản phẩm (`TEST_VIP`/`TEACHER_APPLICATION`) và khoảng ngày (`from`/`to`).
/// - Xem chi tiết đối soát PayOS (`payosOrderCode`, `payosReference`, `payosCode`, `payosStatus`, `paidAt`).
class AdminPaymentsScreen extends ConsumerStatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  ConsumerState<AdminPaymentsScreen> createState() =>
      _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends AdminScreenState<AdminPaymentsScreen> {
  final _search = TextEditingController();
  String _status = 'ALL';
  String _product = 'ALL';
  DateTime? _fromDate;
  DateTime? _toDate;

  @override
  String get title => 'Quản lý giao dịch PayOS';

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
          '/admin/payments',
          query: {
            if (_status != 'ALL') 'status': _status,
            if (_product != 'ALL') 'productType': _product,
            if (_search.text.trim().isNotEmpty) 'keyword': _search.text.trim(),
            if (_fromDate != null)
              'from': DateTimeUtils.formatApiDate(_fromDate!),
            if (_toDate != null) 'to': DateTimeUtils.formatApiDate(_toDate!),
            'page': page,
            'size': 20,
          },
        );
    applyPage(response);
  });

  Future<void> _pickDateRange() async {
    final now = DateTimeUtils.nowInVietnam();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: now,
      initialDateRange: _fromDate != null && _toDate != null
          ? DateTimeRange(start: _fromDate!, end: _toDate!)
          : null,
    );
    if (picked == null) return;
    setState(() {
      _fromDate = picked.start;
      _toDate = picked.end;
      page = 1;
    });
    await load();
  }

  void _resetFilters() {
    _search.clear();
    setState(() {
      _status = 'ALL';
      _product = 'ALL';
      _fromDate = null;
      _toDate = null;
      page = 1;
    });
    load();
  }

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
          title: const Text('Chi tiết đối soát PayOS'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailRow('Người thanh toán', detail['userName'] ?? detail['userEmail']),
                _detailRow('Email', detail['userEmail']),
                _detailRow('Sản phẩm', detail['productNameSnapshot'] ?? detail['productType']),
                _detailRow(
                  'Số tiền',
                  DateTimeUtils.formatVnd(detail['amount'] ?? detail['amountVnd']),
                ),
                _detailRow('Trạng thái', detail['status']),
                _detailRow('Mã giao dịch', detail['transactionReference'], mono: true),
                _detailRow('Mã đơn PayOS', detail['payosOrderCode'], mono: true),
                _detailRow('Mã tham chiếu', detail['payosReference'], mono: true),
                _detailRow('Mã phản hồi', detail['payosCode'], mono: true),
                _detailRow('Trạng thái PayOS', detail['payosStatus']),
                _detailRow('Ngày tạo', DateTimeUtils.formatDateTime(detail['createdAt'])),
                _detailRow('Thanh toán lúc', DateTimeUtils.formatDateTime(detail['paidAt'])),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) {
        AppFeedback.toast(context, parseApiError(error), type: FeedbackType.error);
      }
    }
  }

  Widget _detailRow(String label, dynamic value, {bool mono = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            label,
            style: const TextStyle(color: EditorialColors.muted, fontSize: 13),
          ),
        ),
        Expanded(
          child: Text(
            value?.toString().isNotEmpty == true ? value.toString() : '—',
            textAlign: TextAlign.end,
            style: mono ? EditorialTypography.technical(fontSize: 12) : null,
          ),
        ),
      ],
    ),
  );

  @override
  List<Widget> buildContent(BuildContext context) => [
    TextField(
      controller: _search,
      decoration: const InputDecoration(
        labelText: 'Tìm người thanh toán / Email / Mã đơn PayOS',
      ),
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(
              labelText: 'Trạng thái',
              isDense: true,
            ),
            items: const ['ALL', 'PENDING', 'SUCCESS', 'FAILED', 'CANCELLED', 'EXPIRED']
                .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                .toList(),
            onChanged: (value) => setState(() => _status = value ?? 'ALL'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: _product,
            decoration: const InputDecoration(
              labelText: 'Loại sản phẩm',
              isDense: true,
            ),
            items: const ['ALL', 'TEST_VIP', 'TEACHER_APPLICATION']
                .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                .toList(),
            onChanged: (value) => setState(() => _product = value ?? 'ALL'),
          ),
        ),
      ],
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _pickDateRange,
              icon: const Icon(Icons.date_range, size: 18),
              label: Text(
                _fromDate != null && _toDate != null
                    ? '${DateTimeUtils.formatDate(_fromDate)} – ${DateTimeUtils.formatDate(_toDate)}'
                    : 'Chọn khoảng ngày',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: _resetFilters,
            child: const Text('Đặt lại'),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () {
              page = 1;
              load();
            },
            child: const Text('Tìm'),
          ),
        ),
      ],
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
          onTap: () => _showDetails(row),
          title: Text(
            '${row['productNameSnapshot'] ?? row['productType'] ?? 'Giao dịch'} · ${row['status'] ?? ''}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${row['userEmail'] ?? row['userName'] ?? '—'} · ${DateTimeUtils.formatVnd(row['amount'] ?? row['amountVnd'])}\n${DateTimeUtils.formatDateTime(row['paidAt'] ?? row['createdAt'])}',
          ),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right),
        ),
      ),
  ];
}
