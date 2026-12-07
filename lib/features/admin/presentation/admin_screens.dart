import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';

dynamic _data(dynamic value) =>
    value is Map && value.containsKey('data') ? value['data'] : value;
List<Map<String, dynamic>> _list(dynamic value) {
  final d = _data(value);
  final rows = d is List
      ? d
      : d is Map
      ? d['content']
      : null;
  return rows is List
      ? rows.whereType<Map>().map(Map<String, dynamic>.from).toList()
      : [];
}

String _id(Map<String, dynamic> value) =>
    '${value['id'] ?? value['userId'] ?? value['paymentId'] ?? value['applicationId'] ?? value['testId'] ?? ''}';
void _ignoreRetry() {}

abstract class _AdminScreenState<T extends ConsumerStatefulWidget>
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
    final user =
        ref.read(authControllerProvider).valueOrNull ??
        const <String, dynamic>{};
    return user['role'] == 'ROLE_ADMIN' ||
        '${user['roles'] ?? user['authorities'] ?? ''}'.contains('ROLE_ADMIN');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: [
        IconButton(
          onPressed: load,
          icon: const Icon(Icons.refresh),
          tooltip: 'Làm mới',
        ),
      ],
    ),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            _adminLinks(),
            if (!isAdmin)
              const SizedBox(
                height: 240,
                child: ErrorView(
                  message: 'Chức năng này chỉ dành cho ROLE_ADMIN.',
                  onRetry: _ignoreRetry,
                ),
              ),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (!loading && error != null)
              SizedBox(
                height: 260,
                child: ErrorView(
                  message: 'Không tải được dữ liệu quản trị.',
                  onRetry: load,
                ),
              ),
            if (!loading && error == null && rows.isEmpty && summary.isEmpty)
              const SizedBox(
                height: 240,
                child: EmptyView(message: 'Chưa có dữ liệu.'),
              ),
            if (!loading && error == null) ...buildContent(context),
            if (!loading && error == null && rows.isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton(
                    onPressed: page > 1
                        ? () {
                            page--;
                            load();
                          }
                        : null,
                    child: const Text('Trang trước'),
                  ),
                  Text('Trang $page'),
                  OutlinedButton(
                    onPressed: rows.length >= 20
                        ? () {
                            page++;
                            load();
                          }
                        : null,
                    child: const Text('Trang sau'),
                  ),
                ],
              ),
          ],
        ),
      ),
    ),
  );

  List<Widget> buildContent(BuildContext context) => rows
      .map(
        (r) => Card(
          child: ListTile(
            title: Text(
              '${r['title'] ?? r['userName'] ?? r['productNameSnapshot'] ?? r['statement'] ?? 'Bản ghi ${_id(r)}'}',
            ),
            subtitle: Text(r.toString()),
            isThreeLine: true,
          ),
        ),
      )
      .toList();

  Widget _adminLinks() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _nav('Tổng quan', '/admin/dashboard'),
        _nav('Người dùng', '/admin/users'),
        _nav('Đề thi', '/admin/tests'),
        _nav('Thanh toán', '/admin/payments'),
        _nav('Hồ sơ giáo viên', '/admin/teacher-applications'),
      ],
    ),
  );
  Widget _nav(String label, String route) =>
      OutlinedButton(onPressed: () => context.go(route), child: Text(label));
  Future<void> runAction(
    Future<dynamic> Function() action, {
    String success = 'Đã cập nhật.',
  }) async {
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(success)));
      }
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }
}

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});
  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState
    extends _AdminScreenState<AdminDashboardScreen> {
  DateTime fromDate = DateTime.now().subtract(const Duration(days: 29));
  DateTime toDate = DateTime.now();
  int months = 6;

  String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  @override
  String get title => 'Tổng quan Admin';
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      final results = await Future.wait([
        repo.apiGet('/admin/metrics/overview'),
        repo.apiGet(
          '/admin/metrics/activity/monthly',
          query: {'months': months},
        ),
        repo.apiGet(
          '/admin/metrics/tests',
          query: {'from': _date(fromDate), 'to': _date(toDate)},
        ),
        repo.apiGet(
          '/admin/metrics/activity',
          query: {'from': _date(fromDate), 'to': _date(toDate)},
        ),
        repo.apiGet(
          '/admin/audit-events',
          query: {'page': page - 1, 'size': 20},
        ),
      ]);
      summary = Map<String, dynamic>.from(_data(results[0]) as Map);
      rows = _list(results[4]);
      final activity = _list(results[1]);
      summary['monthlyActivity'] = activity;
      summary['testActivity'] = _list(results[2]);
      summary['dailyActivity'] = _list(results[3]);
    } catch (e) {
      error = e;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  List<Widget> buildContent(BuildContext context) {
    final metrics = summary.entries
        .where(
          (e) => !{
            'monthlyActivity',
            'testActivity',
            'dailyActivity',
          }.contains(e.key),
        )
        .toList();
    final activity = summary['monthlyActivity'] as List? ?? [];
    final tests = summary['testActivity'] as List? ?? [];
    final daily = summary['dailyActivity'] as List? ?? [];
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final range = await showDateRangePicker(
                context: context,
                firstDate: DateTime.now().subtract(const Duration(days: 367)),
                lastDate: DateTime.now(),
                initialDateRange: DateTimeRange(start: fromDate, end: toDate),
              );
              if (!mounted) return;
              if (range == null) return;
              if (range.end.difference(range.start).inDays > 367) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Khoảng ngày tối đa là 367 ngày.'),
                  ),
                );
                return;
              }
              fromDate = range.start;
              toDate = range.end;
              await load();
            },
            icon: const Icon(Icons.date_range),
            label: Text('${_date(fromDate)} — ${_date(toDate)}'),
          ),
          DropdownButton<int>(
            value: months,
            items: List.generate(24, (i) => i + 1)
                .map(
                  (value) => DropdownMenuItem(
                    value: value,
                    child: Text('$value tháng'),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) {
                months = value;
                load();
              }
            },
          ),
        ],
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: metrics.map((e) {
          return SizedBox(
            width: 155,
            child: Card(
              color: EditorialColors.accentSoft,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.key),
                    const SizedBox(height: 8),
                    Text(
                      '${e.value}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
      const SizedBox(height: 16),
      const Text(
        'Hoạt động 6 tháng',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      SizedBox(
        height: 160,
        child: CustomPaint(painter: _ActivityPainter(activity)),
      ),
      const Text(
        'Lượt thi theo ngày',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      SizedBox(
        height: 130,
        child: CustomPaint(painter: _ActivityPainter(tests)),
      ),
      const Text(
        'Hoạt động theo ngày',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      SizedBox(
        height: 130,
        child: CustomPaint(painter: _ActivityPainter(daily)),
      ),
      const Text(
        'Nhật ký thao tác',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      ...rows.map(
        (r) => Card(
          child: ListTile(
            title: Text('${r['action'] ?? 'Audit event'}'),
            subtitle: Text(
              "${r['actorRole'] ?? ''} • ${r['targetType'] ?? ''} ${r['targetId'] ?? ''}\n${r['occurredAtUtc'] ?? ''}",
            ),
            isThreeLine: true,
          ),
        ),
      ),
    ];
  }
}

class _ActivityPainter extends CustomPainter {
  _ActivityPainter(this.values);
  final List values;
  @override
  void paint(Canvas canvas, Size size) {
    final axis = Paint()
      ..color = EditorialColors.line
      ..strokeWidth = 1;
    final bar = Paint()..color = EditorialColors.accent;
    canvas.drawLine(
      Offset(0, size.height - 12),
      Offset(size.width, size.height - 12),
      axis,
    );
    if (values.isEmpty) return;
    final width = size.width / values.length;
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      final map = value is Map ? value : <String, dynamic>{};
      final n =
          (map['count'] ?? map['activityCount'] ?? map['value'] ?? 0) as num;
      final height = (n.toDouble() * 3).clamp(4, size.height - 24).toDouble();
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            i * width + width * .2,
            size.height - 12 - height,
            width * .6,
            height,
          ),
          const Radius.circular(4),
        ),
        bar,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ActivityPainter oldDelegate) =>
      oldDelegate.values != values;
}

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});
  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends _AdminScreenState<AdminUsersScreen> {
  String sortBy = 'createdAt';
  String direction = 'DESC';
  @override
  String get title => 'Quản lý người dùng';
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      rows = _list(
        await ref
            .read(authRepositoryProvider)
            .apiGet(
              '/admin/users',
              query: {
                'page': page - 1,
                'size': 20,
                'keyword': keyword,
                'sortBy': sortBy,
                'direction': direction,
              },
            ),
      );
    } catch (e) {
      error = e;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  List<Widget> buildContent(BuildContext context) {
    final currentId =
        '${(ref.read(authControllerProvider).valueOrNull ?? {})['id'] ?? ''}';
    return [
      TextField(
        decoration: const InputDecoration(
          labelText: 'Tìm tên, email hoặc số điện thoại',
        ),
        onSubmitted: (value) {
          keyword = value;
          load();
        },
      ),
      DropdownButtonFormField<String>(
        initialValue: sortBy,
        decoration: const InputDecoration(labelText: 'Sắp xếp theo'),
        items:
            const [
                  'userName',
                  'userEmail',
                  'isLocked',
                  'createdAt',
                  'totalScore',
                ]
                .map(
                  (value) => DropdownMenuItem(value: value, child: Text(value)),
                )
                .toList(),
        onChanged: (value) {
          sortBy = value ?? 'createdAt';
          page = 1;
          load();
        },
      ),
      DropdownButtonFormField<String>(
        initialValue: direction,
        decoration: const InputDecoration(labelText: 'Thứ tự'),
        items: const [
          DropdownMenuItem(value: 'ASC', child: Text('Tăng dần')),
          DropdownMenuItem(value: 'DESC', child: Text('Giảm dần')),
        ],
        onChanged: (value) {
          direction = value ?? 'DESC';
          page = 1;
          load();
        },
      ),
      ...rows.map((row) {
        final locked = row['isLocked'] == true;
        final self = _id(row) == currentId;
        return Card(
          child: ListTile(
            title: Text('${row['userName'] ?? row['userEmail'] ?? _id(row)}'),
            subtitle: Text(
              "${row['userEmail'] ?? ''} • ${row['userNumberphone'] ?? ''}\n${locked ? 'Đã khóa' : 'Đang hoạt động'}",
            ),
            isThreeLine: true,
            trailing: IconButton(
              tooltip: locked ? 'Mở khóa' : 'Khóa',
              icon: Icon(locked ? Icons.lock_open : Icons.lock),
              onPressed: self
                  ? null
                  : () async {
                      final nextLocked = !locked;
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text(
                            nextLocked
                                ? 'Khóa tài khoản?'
                                : 'Mở khóa tài khoản?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Hủy'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Xác nhận'),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        await runAction(
                          () => ref
                              .read(authRepositoryProvider)
                              .apiPatch(
                                '/admin/changestatus',
                                data: {
                                  'userId': _id(row),
                                  'isLocked': nextLocked,
                                },
                              ),
                        );
                      }
                    },
            ),
          ),
        );
      }),
      const SizedBox(height: 56),
    ];
  }
}

class AdminPaymentsScreen extends ConsumerStatefulWidget {
  const AdminPaymentsScreen({super.key});
  @override
  ConsumerState<AdminPaymentsScreen> createState() =>
      _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends _AdminScreenState<AdminPaymentsScreen> {
  String productType = 'ALL';
  String from = '';
  String to = '';
  @override
  String get title => 'Giao dịch PayOS';
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      rows = _list(
        await ref
            .read(authRepositoryProvider)
            .apiGet(
              '/admin/payments',
              query: {
                'page': page - 1,
                'size': 20,
                'status': filter == 'ALL' ? null : filter,
                'productType': productType == 'ALL' ? null : productType,
                'keyword': keyword,
                'from': from.isEmpty ? null : from,
                'to': to.isEmpty ? null : to,
              },
            ),
      );
    } catch (e) {
      error = e;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  List<Widget> buildContent(BuildContext context) => [
    DropdownButtonFormField<String>(
      initialValue: filter,
      decoration: const InputDecoration(labelText: 'Trạng thái'),
      items: const [
        'ALL',
        'PENDING',
        'SUCCESS',
        'FAILED',
        'CANCELLED',
        'EXPIRED',
      ].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
      onChanged: (v) {
        filter = v ?? 'ALL';
        load();
      },
    ),
    DropdownButtonFormField<String>(
      initialValue: productType,
      decoration: const InputDecoration(labelText: 'Loại sản phẩm'),
      items: const ['ALL', 'TEST_VIP', 'TEACHER_APPLICATION']
          .map((value) => DropdownMenuItem(value: value, child: Text(value)))
          .toList(),
      onChanged: (value) {
        productType = value ?? 'ALL';
        page = 1;
        load();
      },
    ),
    Row(
      children: [
        Expanded(
          child: TextField(
            decoration: const InputDecoration(
              labelText: 'Từ ngày (YYYY-MM-DD)',
            ),
            onChanged: (value) => from = value,
            onSubmitted: (_) {
              page = 1;
              load();
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            decoration: const InputDecoration(
              labelText: 'Đến ngày (YYYY-MM-DD)',
            ),
            onChanged: (value) => to = value,
            onSubmitted: (_) {
              page = 1;
              load();
            },
          ),
        ),
      ],
    ),
    TextField(
      decoration: const InputDecoration(labelText: 'Tìm giao dịch'),
      onSubmitted: (v) {
        keyword = v;
        load();
      },
    ),
    ...rows.map(
      (r) => Card(
        child: ListTile(
          title: Text(
            '${r['productNameSnapshot'] ?? r['productType'] ?? 'Giao dịch'}',
          ),
          subtitle: Text('${r['amount'] ?? ''} VND • ${r['status'] ?? ''}'),
          onTap: () async {
            try {
              final d = _data(
                await ref
                    .read(authRepositoryProvider)
                    .apiGet('/admin/payments/${_id(r)}'),
              );
              if (context.mounted) {
                showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Đối soát PayOS'),
                    content: Text(d.toString()),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Đóng'),
                      ),
                    ],
                  ),
                );
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('$e')));
              }
            }
          },
        ),
      ),
    ),
    const SizedBox(height: 56),
  ];
}

class AdminTeacherApplicationsScreen extends ConsumerStatefulWidget {
  const AdminTeacherApplicationsScreen({super.key});
  @override
  ConsumerState<AdminTeacherApplicationsScreen> createState() =>
      _AdminTeacherApplicationsScreenState();
}

class _AdminTeacherApplicationsScreenState
    extends _AdminScreenState<AdminTeacherApplicationsScreen> {
  @override
  String get title => 'Hồ sơ Giáo viên';
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      rows = _list(
        await ref
            .read(authRepositoryProvider)
            .apiGet(
              '/admin/teacher-applications',
              query: {
                'status': filter == 'ALL' ? null : filter,
                'page': page - 1,
                'size': 20,
              },
            ),
      );
    } catch (e) {
      error = e;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  List<Widget> buildContent(BuildContext context) => [
    DropdownButtonFormField<String>(
      initialValue: filter,
      items: const [
        'ALL',
        'PENDING_PAYMENT',
        'PENDING_REVIEW',
        'APPROVED',
        'REJECTED',
      ].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
      onChanged: (value) {
        filter = value ?? 'ALL';
        load();
      },
    ),
    ...rows.map(
      (row) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${row['userName'] ?? row['userEmail'] ?? 'Ứng viên'}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('${row['status'] ?? ''}'),
              Text('${row['statement'] ?? ''}'),
              Wrap(
                children: [
                  TextButton(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Duyệt hồ sơ?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Hủy'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Duyệt'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await runAction(
                          () => ref
                              .read(authRepositoryProvider)
                              .apiPatch(
                                '/admin/teacher-applications/${_id(row)}/approve',
                              ),
                        );
                      }
                    },
                    child: const Text('Duyệt'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final reason = TextEditingController();
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Từ chối hồ sơ'),
                          content: TextField(
                            controller: reason,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Lý do',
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
                      if (confirmed == true && reason.text.trim().isNotEmpty) {
                        await runAction(
                          () => ref
                              .read(authRepositoryProvider)
                              .apiPatch(
                                '/admin/teacher-applications/${_id(row)}/reject',
                                data: {'reason': reason.text.trim()},
                              ),
                        );
                      }
                    },
                    child: const Text('Từ chối'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    const SizedBox(height: 56),
  ];
}

class AdminTestsScreen extends ConsumerStatefulWidget {
  const AdminTestsScreen({super.key});
  @override
  ConsumerState<AdminTestsScreen> createState() => _AdminTestsScreenState();
}

class _AdminTestsScreenState extends _AdminScreenState<AdminTestsScreen> {
  @override
  String get title => 'Quản lý đề thi';
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      rows = _list(
        await ref
            .read(authRepositoryProvider)
            .apiGet(
              '/exam/admin/list',
              query: {
                'numberPage': page,
                'sizeOfPage': 20,
                'keyWord': keyword,
                'status': filter == 'ALL' ? null : filter,
              },
            ),
      );
    } catch (e) {
      error = e;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _metadata(Map<String, dynamic> r) async {
    final title = TextEditingController(text: '${r['titleTest'] ?? ''}');
    final price = TextEditingController(text: '${r['vipPriceVnd'] ?? ''}');
    bool vip = r['isVip'] == true;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModal) => AlertDialog(
          title: const Text('Metadata đề thi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Tên đề'),
              ),
              SwitchListTile(
                value: vip,
                onChanged: (v) => setModal(() => vip = v),
                title: const Text('Đề VIP'),
              ),
              TextField(
                controller: price,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Giá VND'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(context);
                await runAction(
                  () => ref
                      .read(authRepositoryProvider)
                      .apiPatch(
                        '/exam/update/${_id(r)}/metadata',
                        data: {
                          'titleTest': title.text.trim(),
                          'isVip': vip,
                          'vipPriceVnd': int.tryParse(price.text),
                        },
                      ),
                );
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _create() async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chưa thể tạo đề trên mobile'),
        content: const Text(
          'Tài liệu API chưa mô tả schema CreateTestRequest cho cấu trúc 7 Part và tối đa 200 câu. Tôi đã ghi rõ phần còn thiếu trong docs/planning/OPEN_QUESTIONS.md.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  @override
  List<Widget> buildContent(BuildContext context) => [
    TextField(
      decoration: const InputDecoration(labelText: 'Tìm đề'),
      onSubmitted: (v) {
        keyword = v;
        load();
      },
    ),
    DropdownButtonFormField<String>(
      initialValue: filter,
      items: const [
        'ALL',
        'PUBLISHED',
        'DRAFT',
      ].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
      onChanged: (v) {
        filter = v ?? 'ALL';
        load();
      },
    ),
    Align(
      alignment: Alignment.centerRight,
      child: FilledButton.icon(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('Thêm đề'),
      ),
    ),
    ...rows.map(
      (r) => Card(
        child: ListTile(
          title: Text('${r['titleTest'] ?? 'Đề thi'}'),
          subtitle: Text(
            '${r['status'] ?? ''} • ${r['isVip'] == true ? 'VIP ${r['vipPriceVnd'] ?? ''} VND' : 'Miễn phí'}',
          ),
          trailing: PopupMenuButton<String>(
            onSelected: (a) async {
              final id = _id(r);
              if (a == 'metadata') await _metadata(r);
              if (a == 'publish') {
                await runAction(
                  () => ref
                      .read(authRepositoryProvider)
                      .apiPatch('/exam/$id/publish'),
                );
              }
              if (a == 'draft') {
                await runAction(
                  () => ref
                      .read(authRepositoryProvider)
                      .apiPatch('/exam/$id/draft'),
                );
              }
              if (a == 'delete') {
                await runAction(
                  () => ref
                      .read(authRepositoryProvider)
                      .apiDelete('/exam/delete/$id'),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'metadata', child: Text('Sửa metadata')),
              PopupMenuItem(value: 'publish', child: Text('Xuất bản')),
              PopupMenuItem(value: 'draft', child: Text('Chuyển nháp')),
              PopupMenuItem(value: 'delete', child: Text('Xóa / lưu trữ')),
            ],
          ),
        ),
      ),
    ),
    const SizedBox(height: 56),
  ];
}

