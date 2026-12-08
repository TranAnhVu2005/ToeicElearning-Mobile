import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/providers/network_providers.dart';
import '../../../../core/theme/editorial_colors.dart';
import '../../../../core/theme/editorial_typography.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../admin_shared.dart';

/// Màn hình Tổng quan Quản trị (Admin Dashboard):
/// - Hiển thị KPI trực tuyến (5 phút), đăng nhập hôm nay/tháng, lượt bắt đầu & nộp bài.
/// - Biểu đồ hoạt động theo ngày (`from`..`to` ≤ 367 ngày) và theo tháng (`1–24` tháng).
/// - Nhật ký kiểm toán (`audit-events`) phân trang chuẩn theo `page`.
class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState
    extends AdminScreenState<AdminDashboardScreen> {
  List<Map<String, dynamic>> _dailyTests = [];
  List<Map<String, dynamic>> _dailyActivity = [];
  List<Map<String, dynamic>> _monthlyActivity = [];
  late DateTime _fromDate;
  late DateTime _toDate;
  int _months = 6;

  @override
  String get title => 'Tổng quan quản trị';

  @override
  void initState() {
    super.initState();
    final now = DateTimeUtils.nowInVietnam();
    _toDate = DateTime(now.year, now.month, now.day);
    _fromDate = _toDate.subtract(const Duration(days: 6));
    load();
  }

  @override
  Future<void> load() => loadSafely(() async {
    final api = ref.read(apiClientProvider);
    final queryRange = {
      'from': DateTimeUtils.formatApiDate(_fromDate),
      'to': DateTimeUtils.formatApiDate(_toDate),
    };
    final responses = await Future.wait([
      api.get('/admin/metrics/overview'),
      api.get('/admin/metrics/tests', query: queryRange),
      api.get('/admin/metrics/activity', query: queryRange),
      api.get('/admin/metrics/activity/monthly', query: {'months': _months}),
      api.get('/admin/audit-events', query: {'page': page, 'size': 20}),
    ]);

    summary = ApiClient.mapData(responses[0]);
    _dailyTests = ApiClient.listData(responses[1]);
    _dailyActivity = ApiClient.listData(responses[2]);
    _monthlyActivity = ApiClient.listData(responses[3]);
    applyPage(responses[4]);
  });

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTimeUtils.nowInVietnam(),
      initialDateRange: DateTimeRange(start: _fromDate, end: _toDate),
    );
    if (picked == null) return;
    if (picked.duration.inDays > 366) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Khoảng thời gian thống kê tối đa 367 ngày.'),
          ),
        );
      }
      return;
    }
    setState(() {
      _fromDate = picked.start;
      _toDate = picked.end;
    });
    await load();
  }

  static const _overviewLabels = <String, String>{
    'onlineUsers': 'Người dùng đang online (5 phút)',
    'activeUsers': 'Người dùng đang hoạt động (5 phút)',
    'todayUniqueLoginUsers': 'Người đăng nhập hôm nay',
    'todayLoginCount': 'Lượt đăng nhập hôm nay',
    'monthUniqueLoginUsers': 'Người đăng nhập trong tháng',
    'monthLoginCount': 'Lượt đăng nhập trong tháng',
    'todayStartedAttempts': 'Lượt bắt đầu thi hôm nay',
    'todaySubmittedAttempts': 'Lượt nộp bài hôm nay',
    'monthStartedAttempts': 'Lượt bắt đầu thi tháng này',
    'monthSubmittedAttempts': 'Lượt nộp bài tháng này',
    'reportingTimeZone': 'Múi giờ báo cáo',
    'reportDate': 'Ngày báo cáo',
  };

  @override
  List<Widget> buildContent(BuildContext context) {
    final maxMonthlyAttempts = _monthlyActivity.fold<int>(
      1,
      (maxVal, row) {
        final s = (row['submittedAttempts'] as num?)?.toInt() ?? 0;
        final st = (row['startedAttempts'] as num?)?.toInt() ?? 0;
        final top = s > st ? s : st;
        return top > maxVal ? top : maxVal;
      },
    );

    return [
      const Text(
        'Chỉ số tổng quan',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      for (final entry in summary.entries)
        if (entry.value != null)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(3),
              side: const BorderSide(color: EditorialColors.lineLight),
            ),
            child: ListTile(
              dense: true,
              title: Text(_overviewLabels[entry.key] ?? entry.key),
              trailing: Text(
                '${entry.value}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: EditorialColors.accent,
                  fontFeatures: EditorialTypography.tabularFigures,
                ),
              ),
            ),
          ),
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Text(
              'Hoạt động theo ngày',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          OutlinedButton.icon(
            onPressed: _pickRange,
            icon: const Icon(Icons.date_range, size: 18),
            label: Text(
              '${DateTimeUtils.formatDate(_fromDate)} – ${DateTimeUtils.formatDate(_toDate)}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (_dailyActivity.isEmpty && _dailyTests.isEmpty)
        const Text(
          'Chưa có số liệu trong khoảng ngày này.',
          style: TextStyle(color: EditorialColors.muted),
        )
      else
        for (final row in _dailyActivity.isNotEmpty ? _dailyActivity : _dailyTests)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(3),
              side: const BorderSide(color: EditorialColors.lineLight),
            ),
            child: ListTile(
              dense: true,
              title: Text(
                DateTimeUtils.formatDate(row['date']),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Đăng nhập: ${row['loginCount'] ?? 0} (${row['uniqueLoginUsers'] ?? 0} người) · Bắt đầu: ${row['startedAttempts'] ?? 0} · Nộp bài: ${row['submittedAttempts'] ?? 0}',
                style: const TextStyle(
                  fontSize: 12,
                  fontFeatures: EditorialTypography.tabularFigures,
                ),
              ),
            ),
          ),
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Thống kê theo tháng',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          DropdownButton<int>(
            value: _months,
            items: const [3, 6, 12, 24]
                .map((m) => DropdownMenuItem(value: m, child: Text('$m tháng')))
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _months = v);
              load();
            },
          ),
        ],
      ),
      const SizedBox(height: 8),
      for (final row in _monthlyActivity)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    (row['month'] ?? '').toString(),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'Nộp: ${row['submittedAttempts'] ?? 0} / Bắt đầu: ${row['startedAttempts'] ?? 0}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: EditorialColors.muted,
                      fontFeatures: EditorialTypography.tabularFigures,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value:
                    ((row['submittedAttempts'] as num?)?.toInt() ?? 0) /
                    maxMonthlyAttempts,
                minHeight: 8,
                backgroundColor: EditorialColors.secondary,
              ),
            ],
          ),
        ),
      const Padding(
        padding: EdgeInsets.only(top: 16, bottom: 8),
        child: Text(
          'Nhật ký quản trị (Audit Events)',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      for (final row in rows)
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(3),
            side: const BorderSide(color: EditorialColors.lineLight),
          ),
          child: ListTile(
            title: Text(
              '${row['action'] ?? row['eventType'] ?? 'Thao tác'} · ${row['outcome'] ?? ''}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Actor: ${row['actorUserId'] ?? '—'} · Target: ${row['targetType'] ?? '—'} (${row['targetId'] ?? '—'})\n${DateTimeUtils.formatDateTime(row['createdAt'])}',
              style: EditorialTypography.technical(fontSize: 12),
            ),
            isThreeLine: true,
          ),
        ),
    ];
  }
}
