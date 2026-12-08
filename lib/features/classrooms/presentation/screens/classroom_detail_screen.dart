import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/editorial_colors.dart';
import '../../../../core/theme/editorial_typography.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/utils/error_utils.dart';
import '../../../../core/utils/role_utils.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../auth/application/auth_controller.dart';
import '../../data/classrooms_repository.dart';
import '../widgets/classroom_banner.dart';
import 'pdf_preview_screen.dart';

part 'parts/classroom_classwork_tab.dart';
part 'parts/classroom_dialogs.dart';
part 'parts/classroom_grades_tab.dart';
part 'parts/classroom_people_tab.dart';
part 'parts/classroom_stream_tab.dart';

/// Màn hình Chi tiết Lớp học kiểu Google Classroom gồm 4 tab:
/// - **Bảng tin (`Stream`)**: Hiển thị banner/màu chủ đề, mã lớp, đăng thông báo gửi Gmail & in-app.
/// - **Bài tập (`Classwork`)**: Tài liệu PDF (xem trước native/tải/xóa), đề riêng lớp và bài tập TOEIC/PDF.
/// - **Mọi người (`People`)**: Mời hàng loạt ≤ 100 Gmail, lọc và duyệt/chặn/xóa thành viên.
/// - **Điểm số (`Grades`)**: Tổng hợp điểm cá nhân (học viên) hoặc danh sách nộp/chấm điểm 0–990 & nhận xét (giáo viên).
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
  Map<String, dynamic> _cls = {};
  List<Map<String, dynamic>> _assignments = [];
  List<Map<String, dynamic>> _materials = [];
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _assignableTests = [];
  String _memberFilter = 'ALL';
  bool _loading = true;
  Object? _error;

  final _title = TextEditingController();
  final _content = TextEditingController();

  String get _base => '/classrooms/${widget.classroomId}';

  bool get _isOwnerTeacher {
    final user = ref.read(authControllerProvider).valueOrNull;
    if (!RoleUtils.isTeacher(user)) return false;
    if (_cls.isEmpty) return true;
    final ownerFlag = _cls['owner'] == true || _cls['isOwner'] == true;
    final teacherId = _cls['teacherId']?.toString();
    final userId = user?['id']?.toString();
    return ownerFlag || (teacherId != null && teacherId == userId);
  }

  void _refresh(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  void initState() {
    super.initState();
    _cls = Map<String, dynamic>.from(widget.classroom ?? const {});
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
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
      final repo = ref.read(classroomsRepositoryProvider);
      final baseResults = await Future.wait([
        repo.myClassrooms(),
        repo.getAssignments(widget.classroomId),
        repo.getMaterials(widget.classroomId),
      ]);
      final myClasses = baseResults[0];
      final matched = myClasses
          .where((c) => (c['id'] ?? '').toString() == widget.classroomId)
          .firstOrNull;
      if (matched != null) {
        _cls = matched;
      }
      _assignments = baseResults[1];
      _materials = baseResults[2];

      if (_isOwnerTeacher) {
        final extra = await Future.wait([
          repo.getMembers(
            widget.classroomId,
            status: _memberFilter == 'ALL' ? null : _memberFilter,
          ),
          repo.getAssignableTests(widget.classroomId),
        ]);
        _members = extra[0];
        _assignableTests = extra[1];
      }
    } catch (error) {
      _error = error;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _reloadMembers() async {
    if (!_isOwnerTeacher) return;
    try {
      _members = await ref.read(classroomsRepositoryProvider).getMembers(
            widget.classroomId,
            status: _memberFilter == 'ALL' ? null : _memberFilter,
          );
      if (mounted) setState(() {});
    } catch (e) {
      _showError(e);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    AppFeedback.toast(context, parseApiError(error), type: FeedbackType.error);
  }

  @override
  Widget build(BuildContext context) {
    final cls = _cls;
    return Scaffold(
      appBar: AppBar(
        title: Text('${cls['className'] ?? 'Lớp học'}'),
        actions: [
          if (_isOwnerTeacher && _tabs.index == 1)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: _createAssignment,
                icon: const Icon(Icons.assignment_add),
                label: const Text('Giao bài'),
              ),
            ),
        ],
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
            ? ErrorView(
                message: parseApiError(
                  _error!,
                  fallback: 'Không tải được nội dung lớp.',
                ),
                onRetry: _load,
              )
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
    );
  }
}
