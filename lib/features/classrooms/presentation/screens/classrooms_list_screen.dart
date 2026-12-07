import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/providers/network_providers.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../auth/application/auth_controller.dart';
class ClassroomsScreen extends ConsumerStatefulWidget {
  const ClassroomsScreen({super.key, this.joinCode});
  final String? joinCode;

  @override
  ConsumerState<ClassroomsScreen> createState() => _ClassroomsScreenState();
}

class _ClassroomsScreenState extends ConsumerState<ClassroomsScreen> {
  List<Map<String, dynamic>> _classes = [];
  bool _loading = true;
  Object? _error;
  final _join = TextEditingController();
  bool get _teacher {
    final user = ref.read(authControllerProvider).valueOrNull ?? {};
    final roles = user['roles'] ?? user['authorities'] ?? user['role'];
    return roles.toString().contains('TEACHER');
  }

  @override
  void initState() {
    super.initState();
    _join.text = widget.joinCode ?? '';
    _load();
    if (_join.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _joinClass());
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _classes = ApiClient.listData(
        await ref.read(apiClientProvider).get('/classrooms/mine'),
      );
    } catch (error) {
      _error = error;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _joinClass() async {
    if (_join.text.trim().isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .post('/classrooms/join', data: {'classCode': _join.text.trim()});
      _join.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã gửi yêu cầu tham gia lớp.')),
        );
      }
      await _load();
    } catch (error) {
      _message(error);
    }
  }

  void _message(Object error) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không thể thực hiện: $error')));
    }
  }

  Future<void> _createClass() async {
    final name = TextEditingController();
    final description = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tạo lớp học mới'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Tên lớp'),
            ),
            TextField(
              controller: description,
              maxLength: 2000,
              decoration: const InputDecoration(labelText: 'Mô tả'),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tạo lớp'),
          ),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .post(
            '/classrooms',
            data: {
              'className': name.text.trim(),
              'description': description.text.trim(),
            },
          );
      await _load();
    } catch (error) {
      _message(error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lớp học')),
    floatingActionButton: _teacher
        ? FloatingActionButton.extended(
            onPressed: _createClass,
            icon: const Icon(Icons.add),
            label: const Text('Tạo lớp'),
          )
        : null,
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Tham gia lớp học',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _join,
                      decoration: const InputDecoration(
                        labelText: 'Mã lớp',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _joinClass,
                      child: const Text('Gửi yêu cầu tham gia'),
                    ),
                  ],
                ),
              ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null)
              SizedBox(
                height: 240,
                child: ErrorView(
                  message: 'Không tải được danh sách lớp.',
                  onRetry: _load,
                ),
              ),
            if (!_loading && _error == null && _classes.isEmpty)
              const SizedBox(
                height: 240,
                child: EmptyView(message: 'Bạn chưa có lớp học nào.'),
              ),
            ..._classes.map(
              (item) => Card(
                child: ListTile(
                  minVerticalPadding: 12,
                  title: Text(
                    '${item['className'] ?? item['name'] ?? 'Lớp học'}',
                  ),
                  subtitle: Text(
                    '${item['teacherName'] ?? ''}\n${item['memberStatus'] ?? item['status'] ?? ''}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(
                    '/classrooms/${item['id'] ?? item['classroomId']}',
                    extra: item,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
