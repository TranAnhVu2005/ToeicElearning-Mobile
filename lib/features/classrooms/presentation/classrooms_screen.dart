import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';

dynamic _payload(dynamic value) =>
    value is Map && value.containsKey('data') ? value['data'] : value;

List<Map<String, dynamic>> _rows(dynamic value) {
  final data = _payload(value);
  final list = data is List
      ? data
      : data is Map
      ? data['content']
      : null;
  return list is List
      ? list.whereType<Map>().map(Map<String, dynamic>.from).toList()
      : <Map<String, dynamic>>[];
}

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
      _classes = _rows(
        await ref.read(authRepositoryProvider).apiGet('/classrooms/mine'),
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
          .read(authRepositoryProvider)
          .apiPost('/classrooms/join', data: {'classCode': _join.text.trim()});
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
          .read(authRepositoryProvider)
          .apiPost(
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

class ClassroomDetailScreen extends ConsumerStatefulWidget {
  const ClassroomDetailScreen({
    super.key,
    required this.classroomId,
    this.classroom,
  });
  final String classroomId;
  final Map<String, dynamic>? classroom;
  @override
  ConsumerState<ClassroomDetailScreen> createState() =>
      _ClassroomDetailScreenState();
}

class _ClassroomDetailScreenState extends ConsumerState<ClassroomDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  List<Map<String, dynamic>> _assignments = [], _materials = [], _members = [];
  List<Map<String, dynamic>> _assignableTests = [];
  bool _loading = true;
  Object? _error;
  final _title = TextEditingController();
  final _content = TextEditingController();
  String get _base => '/classrooms/${widget.classroomId}';
  bool get _teacher => (ref.read(authControllerProvider).valueOrNull ?? {})
      .toString()
      .contains('TEACHER');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      final results = await Future.wait([
        repo.apiGet('$_base/assignments'),
        repo.apiGet('$_base/materials'),
      ]);
      _assignments = _rows(results[0]);
      _materials = _rows(results[1]);
      if (_teacher) {
        final extra = await Future.wait([
          repo.apiGet('$_base/members'),
          repo.apiGet(
            '/exam/classrooms/${widget.classroomId}/tests/assignable',
            query: {'numberPage': 1, 'sizeOfPage': 100},
          ),
        ]);
        _members = _rows(extra[0]);
        _assignableTests = _rows(extra[1]);
      }
    } catch (error) {
      _error = error;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _toast(Object error) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _announce() async {
    if (_title.text.trim().isEmpty || _content.text.trim().isEmpty) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .apiPost(
            '$_base/announcements',
            data: {
              'title': _title.text.trim(),
              'content': _content.text.trim(),
            },
          );
      _title.clear();
      _content.clear();
      _toast('Đã đăng thông báo.');
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _inviteMembers() async {
    final emails = TextEditingController();
    final message = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mời học viên qua Gmail'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emails,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Email, phân tách bằng dấu phẩy hoặc xuống dòng',
              ),
            ),
            TextField(
              controller: message,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Lời nhắn'),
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
            child: const Text('Gửi lời mời'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final list = emails.text
        .split(RegExp(r'[,;\s]+'))
        .where((email) => email.contains('@'))
        .toSet()
        .toList();
    if (list.isEmpty || list.length > 100) {
      _toast('Nhập từ 1 đến 100 địa chỉ email hợp lệ.');
      return;
    }
    try {
      await ref
          .read(authRepositoryProvider)
          .apiPost(
            '$_base/invitations',
            data: {'emails': list, 'message': message.text.trim()},
          );
      _toast('Đã gửi lời mời.');
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _editClass(Map<String, dynamic> cls) async {
    final name = TextEditingController(text: '${cls['className'] ?? ''}');
    final description = TextEditingController(
      text: '${cls['description'] ?? ''}',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chỉnh sửa lớp'),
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
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Mô tả'),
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
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .apiPut(
            _base,
            data: {
              'className': name.text.trim(),
              'description': description.text.trim(),
            },
          );
      await _load();
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _changeAppearance(Map<String, dynamic> cls) async {
    const colors = [
      '#1D4ED8',
      '#7C3AED',
      '#DB2777',
      '#DC2626',
      '#EA580C',
      '#16A34A',
      '#0891B2',
      '#475569',
    ];
    String color = '${cls['themeColor'] ?? colors.first}';
    final banner = TextEditingController(text: '${cls['bannerUrl'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Tùy chỉnh giao diện lớp'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                children: colors
                    .map(
                      (value) => InkWell(
                        onTap: () => setDialog(() => color = value),
                        child: CircleAvatar(
                          backgroundColor: Color(
                            int.parse(value.substring(1), radix: 16) |
                                0xFF000000,
                          ),
                          child: color == value
                              ? const Icon(Icons.check, color: Colors.white)
                              : null,
                        ),
                      ),
                    )
                    .toList(),
              ),
              TextField(
                controller: banner,
                decoration: const InputDecoration(
                  labelText: 'URL ảnh bìa (tùy chọn)',
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  final picked = await FilePicker.platform.pickFiles(
                    type: FileType.custom,
                    allowedExtensions: ['jpg', 'jpeg', 'png'],
                    withData: true,
                  );
                  if (!mounted ||
                      picked == null ||
                      picked.files.single.bytes == null) {
                    return;
                  }
                  final file = picked.files.single;
                  if (file.size > 5 * 1024 * 1024) {
                    _toast('Ảnh bìa không được vượt quá 5 MiB.');
                    return;
                  }
                  try {
                    final response = _payload(
                      await ref.read(authRepositoryProvider).apiUpload(
                        '/media/upload',
                        {
                          'file': MultipartFile.fromBytes(
                            file.bytes!,
                            filename: file.name,
                          ),
                          'folder': 'classrooms',
                          'privateExamMedia': false,
                        },
                      ),
                    );
                    if (response is Map && response['url'] != null) {
                      setDialog(() => banner.text = '${response['url']}');
                    }
                  } catch (error) {
                    _toast(error);
                  }
                },
                icon: const Icon(Icons.upload_file),
                label: const Text('Tải ảnh bìa lên'),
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
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .apiPatch(
            '$_base/appearance',
            data: {
              'themeColor': color,
              'bannerUrl': banner.text.trim().isEmpty
                  ? null
                  : banner.text.trim(),
            },
          );
      await _load();
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _uploadMaterial() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (result == null || result.files.single.bytes == null) return;
    final file = result.files.single;
    if (file.size > 10 * 1024 * 1024) {
      _toast('PDF không được vượt quá 10 MiB.');
      return;
    }
    try {
      await ref.read(authRepositoryProvider).apiUpload('$_base/materials', {
        'title': file.name,
        'file': MultipartFile.fromBytes(file.bytes!, filename: file.name),
        'notify': false,
        'assignmentAttachment': false,
      });
      await _load();
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _previewMaterial(Map<String, dynamic> item) async {
    final id = item['id'] ?? item['materialId'];
    try {
      final bytes = await ref
          .read(authRepositoryProvider)
          .apiBytes('$_base/materials/$id/preview');
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfPreviewScreen(
            bytes: Uint8List.fromList(bytes),
            title: '${item['title'] ?? 'Tài liệu'}',
          ),
        ),
      );
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _downloadMaterial(Map<String, dynamic> item) async {
    try {
      final response = _payload(
        await ref
            .read(authRepositoryProvider)
            .apiGet(
              '$_base/materials/${item['id'] ?? item['materialId']}/download',
            ),
      );
      final url = response is Map ? response['url']?.toString() : null;
      if (url != null) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _memberStatus(Map<String, dynamic> member, String status) async {
    try {
      await ref
          .read(authRepositoryProvider)
          .apiPatch(
            '$_base/members/${member['id'] ?? member['memberId']}',
            data: {'status': status},
          );
      await _load();
    } catch (error) {
      _toast(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cls = widget.classroom ?? const <String, dynamic>{};
    return Scaffold(
      appBar: AppBar(
        title: Text('${cls['className'] ?? 'Lớp học'}'),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Bảng tin'),
            Tab(text: 'Bài tập'),
            Tab(text: 'Mọi người'),
            Tab(text: 'Điểm số'),
          ],
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? ErrorView(message: 'Không tải được nội dung lớp.', onRetry: _load)
            : TabBarView(
                controller: _tabs,
                children: [
                  _streamTab(cls),
                  _classworkTab(),
                  _peopleTab(),
                  _gradesTab(),
                ],
              ),
      ),
      floatingActionButton: _teacher && _tabs.index == 1
          ? FloatingActionButton.extended(
              onPressed: _createAssignment,
              icon: const Icon(Icons.assignment_add),
              label: const Text('Giao bài'),
            )
          : null,
    );
  }

  Widget _streamTab(Map<String, dynamic> cls) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: EditorialColors.accentSoft,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mã lớp: ${cls['joinCode'] ?? '—'}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_teacher)
                  Wrap(
                    children: [
                      TextButton.icon(
                        onPressed: () => _editClass(cls),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Chỉnh sửa lớp'),
                      ),
                      TextButton.icon(
                        onPressed: () => _changeAppearance(cls),
                        icon: const Icon(Icons.palette_outlined),
                        label: const Text('Giao diện'),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          try {
                            await ref
                                .read(authRepositoryProvider)
                                .apiPost('$_base/join-code/rotate');
                            await _load();
                          } catch (error) {
                            _toast(error);
                          }
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Đổi mã lớp'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        if (_teacher) ...[
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: _inviteMembers,
              icon: const Icon(Icons.mail_outline),
              label: const Text('Mời qua Gmail'),
            ),
          ),
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Tiêu đề thông báo'),
          ),
          TextField(
            controller: _content,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Nội dung'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _announce,
            child: const Text('Đăng thông báo'),
          ),
        ],
        const EmptyView(
          message: 'Các thông báo lớp sẽ hiển thị tại đây.',
          icon: Icons.campaign_outlined,
        ),
      ],
    ),
  );

  Widget _classworkTab() => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Tài liệu học tập',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            if (_teacher)
              IconButton(
                onPressed: _uploadMaterial,
                icon: const Icon(Icons.upload_file),
                tooltip: 'Tải PDF lên',
              ),
          ],
        ),
        if (_materials.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Đã dùng ${(_materials.fold<int>(0, (sum, item) => sum + ((item['sizeBytes'] ?? item['fileSizeBytes'] ?? 0) as num).toInt()) / (1024 * 1024)).toStringAsFixed(1)} / 512 MiB',
            ),
          ),
        ..._materials.map(
          (m) => Card(
            child: ListTile(
              title: Text('${m['title'] ?? 'Tài liệu PDF'}'),
              subtitle: Text('${m['fileSizeBytes'] ?? ''} bytes'),
              onTap: () => _previewMaterial(m),
              trailing: PopupMenuButton<String>(
                onSelected: (action) async {
                  if (action == 'download') await _downloadMaterial(m);
                  if (!mounted) return;
                  if (action == 'delete') {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Xóa tài liệu?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Hủy'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Xóa'),
                          ),
                        ],
                      ),
                    );
                    if (!mounted) return;
                    if (confirm == true) {
                      try {
                        await ref
                            .read(authRepositoryProvider)
                            .apiDelete(
                              '$_base/materials/${m['id'] ?? m['materialId']}',
                            );
                        await _load();
                      } catch (e) {
                        _toast(e);
                      }
                    }
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'download', child: Text('Tải về')),
                  if (_teacher)
                    const PopupMenuItem(value: 'delete', child: Text('Xóa')),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 32),
        const Text(
          'Bài tập',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        if (_assignments.isEmpty)
          const EmptyView(message: 'Chưa có bài tập nào.'),
        ..._assignments.map(
          (a) => Card(
            child: ListTile(
              title: Text('${a['title'] ?? 'Bài tập'}'),
              subtitle: Text(
                "${a['instructions'] ?? ''}\nHạn nộp: ${a['deadline'] ?? '—'}",
              ),
              isThreeLine: true,
              onTap: () => _openAssignment(a),
              trailing: _teacher
                  ? PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') _editAssignment(a);
                        if (value == 'delete') _deleteAssignment(a);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Sửa / gia hạn'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Xóa bài tập'),
                        ),
                      ],
                    )
                  : null,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _peopleTab() => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        if (_members.isEmpty) const EmptyView(message: 'Chưa có thành viên.'),
        ..._members.map(
          (member) => ListTile(
            title: Text(
              '${member['userName'] ?? member['name'] ?? 'Học viên'}',
            ),
            subtitle: Text('${member['status'] ?? ''}'),
            trailing: _teacher
                ? PopupMenuButton<String>(
                    onSelected: (value) => _memberStatus(member, value),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'APPROVED', child: Text('Duyệt')),
                      PopupMenuItem(value: 'BLOCKED', child: Text('Chặn')),
                      PopupMenuItem(value: 'REMOVED', child: Text('Xóa')),
                    ],
                  )
                : null,
          ),
        ),
      ],
    ),
  );

  Widget _gradesTab() => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (_assignments.isEmpty)
          const EmptyView(message: 'Chưa có bài tập để hiển thị điểm.'),
        ..._assignments.map(
          (assignment) => Card(
            child: ListTile(
              title: Text('${assignment['title'] ?? 'Bài tập'}'),
              subtitle: Text(
                'Trạng thái: ${assignment['submissionStatus'] ?? assignment['status'] ?? '—'} • Điểm: ${assignment['score'] ?? '—'}\n${assignment['teacherComment'] ?? ''}',
              ),
              isThreeLine: true,
              trailing: _teacher ? const Icon(Icons.chevron_right) : null,
              onTap: _teacher ? () => _openAssignment(assignment) : null,
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _createAssignment() async {
    final title = TextEditingController();
    final instructions = TextEditingController();
    String? selectedTest;
    String? selectedMaterial;
    String latePolicy = 'ACCEPT_AND_MARK_LATE';
    DateTime deadline = DateTime.now().add(const Duration(days: 7));
    bool pdfMode = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Giao bài tập'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Tên bài'),
              ),
              TextField(
                controller: instructions,
                decoration: const InputDecoration(labelText: 'Hướng dẫn'),
              ),
              TextButton.icon(
                onPressed: () async {
                  final chosen = await showDatePicker(
                    context: context,
                    initialDate: deadline,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (chosen != null) {
                    setDialog(
                      () => deadline = DateTime(
                        chosen.year,
                        chosen.month,
                        chosen.day,
                        deadline.hour,
                        deadline.minute,
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.calendar_today),
                label: Text(
                  'Hạn nộp: ${deadline.year}-${deadline.month.toString().padLeft(2, '0')}-${deadline.day.toString().padLeft(2, '0')}',
                ),
              ),
              SwitchListTile(
                value: pdfMode,
                onChanged: (value) => setDialog(() => pdfMode = value),
                title: const Text('Bài nộp PDF'),
              ),
              if (pdfMode)
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'PDF đính kèm'),
                  items: _materials
                      .map(
                        (m) => DropdownMenuItem(
                          value: '${m['id'] ?? m['materialId']}',
                          child: Text('${m['title'] ?? 'Tài liệu'}'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => selectedMaterial = value,
                )
              else
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'Đề TOEIC'),
                  items: _assignableTests
                      .map(
                        (t) => DropdownMenuItem(
                          value: '${t['id'] ?? t['testId']}',
                          child: Text(
                            '${t['titleTest'] ?? t['title'] ?? 'Đề thi'}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => selectedTest = value,
                ),
              DropdownButtonFormField<String>(
                initialValue: 'ACCEPT_AND_MARK_LATE',
                decoration: const InputDecoration(
                  labelText: 'Chính sách nộp trễ',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'ACCEPT_AND_MARK_LATE',
                    child: Text('Chấp nhận và đánh dấu trễ'),
                  ),
                  DropdownMenuItem(
                    value: 'REJECT_AFTER_DEADLINE',
                    child: Text('Từ chối sau hạn'),
                  ),
                ],
                onChanged: (value) =>
                    latePolicy = value ?? 'ACCEPT_AND_MARK_LATE',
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
              child: const Text('Tạo'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .apiPost(
            '$_base/assignments',
            data: {
              'title': title.text.trim(),
              'instructions': instructions.text.trim(),
              'testId': pdfMode ? null : selectedTest,
              'materialId': pdfMode ? selectedMaterial : null,
              'deadline': deadline.toIso8601String().split('.').first,
              'latePolicy': latePolicy,
            },
          );
      await _load();
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _openAssignment(Map<String, dynamic> item) async {
    final id = item['id'] ?? item['assignmentId'];
    if (!_teacher) {
      if ((item['type'] ?? item['assignmentType']) == 'PDF' ||
          item['materialId'] != null) {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
          withData: true,
        );
        if (!mounted) return;
        if (result == null || result.files.single.bytes == null) return;
        final f = result.files.single;
        if (f.size > 10 * 1024 * 1024) {
          _toast('PDF không được vượt quá 10 MiB.');
          return;
        }
        final note = TextEditingController();
        final submit = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Nộp bài PDF'),
            content: TextField(
              controller: note,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Ghi chú (tùy chọn)',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Nộp bài'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (submit != true) return;
        try {
          await ref.read(authRepositoryProvider).apiUpload(
            '/classrooms/assignments/$id/pdf-submissions',
            {
              'file': MultipartFile.fromBytes(f.bytes!, filename: f.name),
              'note': note.text.trim(),
            },
          );
          _toast('Đã nộp bài PDF.');
        } catch (error) {
          _toast(error);
        }
      } else {
        final testId = item['testId'];
        if (testId != null && mounted) {
          context.push('/exam/take/$testId?assignmentId=$id');
        }
      }
      return;
    }
    try {
      final repo = ref.read(authRepositoryProvider);
      final results = await Future.wait([
        repo.apiGet(
          '/classrooms/assignments/$id/submissions',
          query: {'sortBy': 'name', 'direction': 'ASC'},
        ),
        repo.apiGet('/classrooms/assignments/$id/summary'),
      ]);
      final rows = _rows(results[0]);
      final summary = _payload(results[1]);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Bài nộp: ${item['title'] ?? ''}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (summary is Map)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Tổng quan: $summary'),
                ),
              if (rows.isEmpty) const EmptyView(message: 'Chưa có bài nộp.'),
              ...rows.map((r) {
                final isPdf =
                    r['submissionId'] != null || r['fileName'] != null;
                return ListTile(
                  title: Text(
                    '${r['userName'] ?? r['studentName'] ?? 'Học viên'}',
                  ),
                  subtitle: Text(
                    '${r['status'] ?? (r['isLate'] == true ? 'Nộp trễ' : 'Đã nộp')} • ${r['score'] ?? 'Chưa chấm'}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Xem bài',
                        onPressed: () => isPdf
                            ? _previewSubmission(r)
                            : _viewExamSubmission(r),
                        icon: const Icon(Icons.visibility_outlined),
                      ),
                      if (isPdf)
                        IconButton(
                          tooltip: 'Chấm PDF',
                          onPressed: () => _gradePdf(r),
                          icon: const Icon(Icons.edit_note),
                        ),
                      if (!isPdf &&
                          (r['resultId'] ?? r['testResultId']) != null)
                        IconButton(
                          tooltip: 'Nhận xét',
                          onPressed: () => _feedbackExam(r),
                          icon: const Icon(Icons.comment_outlined),
                        ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      );
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _editAssignment(Map<String, dynamic> assignment) async {
    final title = TextEditingController(text: '${assignment['title'] ?? ''}');
    final instructions = TextEditingController(
      text: '${assignment['instructions'] ?? ''}',
    );
    final id = assignment['id'] ?? assignment['assignmentId'];
    String latePolicy = '${assignment['latePolicy'] ?? 'ACCEPT_AND_MARK_LATE'}';
    DateTime deadline =
        DateTime.tryParse('${assignment['deadline'] ?? ''}') ??
        DateTime.now().add(const Duration(days: 7));
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Sửa bài tập / gia hạn'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Tên bài'),
              ),
              TextField(
                controller: instructions,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Hướng dẫn'),
              ),
              TextButton.icon(
                onPressed: () async {
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: deadline,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (selected != null) {
                    setDialog(
                      () => deadline = DateTime(
                        selected.year,
                        selected.month,
                        selected.day,
                        deadline.hour,
                        deadline.minute,
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  'Hạn nộp: ${deadline.year}-${deadline.month.toString().padLeft(2, '0')}-${deadline.day.toString().padLeft(2, '0')}',
                ),
              ),
              DropdownButtonFormField<String>(
                initialValue: latePolicy,
                decoration: const InputDecoration(
                  labelText: 'Chính sách nộp trễ',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'ACCEPT_AND_MARK_LATE',
                    child: Text('Chấp nhận và đánh dấu trễ'),
                  ),
                  DropdownMenuItem(
                    value: 'REJECT_AFTER_DEADLINE',
                    child: Text('Từ chối sau hạn'),
                  ),
                ],
                onChanged: (value) => latePolicy = value ?? latePolicy,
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
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .apiPatch(
            '/classrooms/assignments/$id',
            data: {
              'title': title.text.trim(),
              'instructions': instructions.text.trim(),
              'deadline': deadline.toIso8601String().split('.').first,
              'latePolicy': latePolicy,
            },
          );
      await _load();
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _deleteAssignment(Map<String, dynamic> assignment) async {
    final id = assignment['id'] ?? assignment['assignmentId'];
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa bài tập?'),
        content: const Text(
          'Thao tác này sẽ xóa bài tập và các tệp PDF nộp kèm.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .apiDelete('/classrooms/assignments/$id');
      await _load();
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _previewSubmission(Map<String, dynamic> row) async {
    try {
      final bytes = await ref
          .read(authRepositoryProvider)
          .apiBytes(
            '/classrooms/assignments/pdf-submissions/${row['submissionId'] ?? row['id']}/preview',
          );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfPreviewScreen(
            bytes: Uint8List.fromList(bytes),
            title: '${row['fileName'] ?? 'Bài nộp PDF'}',
          ),
        ),
      );
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _viewExamSubmission(Map<String, dynamic> row) async {
    final resultId = row['resultId'] ?? row['testResultId'];
    if (resultId == null) return;
    try {
      final result = _payload(
        await ref
            .read(authRepositoryProvider)
            .apiGet('/exam/assignment-results/$resultId'),
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Bài làm TOEIC'),
          content: SingleChildScrollView(child: Text('$result')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _feedbackExam(Map<String, dynamic> row) async {
    final comment = TextEditingController(
      text: '${row['teacherComment'] ?? ''}',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nhận xét bài làm'),
        content: TextField(
          controller: comment,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Nhận xét'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .apiPatch(
            '/classrooms/assignments/submissions/${row['resultId'] ?? row['testResultId']}/feedback',
            data: {'comment': comment.text.trim()},
          );
      _toast('Đã lưu nhận xét.');
    } catch (error) {
      _toast(error);
    }
  }

  Future<void> _gradePdf(Map<String, dynamic> row) async {
    final score = TextEditingController(text: '${row['score'] ?? ''}');
    final comment = TextEditingController(text: '${row['comment'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chấm bài PDF'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: score,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Điểm 0–990'),
            ),
            TextField(
              controller: comment,
              decoration: const InputDecoration(labelText: 'Nhận xét'),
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
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .apiPatch(
            '/classrooms/assignments/pdf-submissions/${row['id'] ?? row['submissionId']}/feedback',
            data: {
              'score': int.tryParse(score.text),
              'comment': comment.text.trim(),
            },
          );
      await _load();
    } catch (error) {
      _toast(error);
    }
  }
}

class PdfPreviewScreen extends StatelessWidget {
  const PdfPreviewScreen({super.key, required this.bytes, required this.title});
  final Uint8List bytes;
  final String title;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(child: PdfViewer.data(bytes, sourceName: title)),
  );
}
