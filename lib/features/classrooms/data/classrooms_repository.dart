import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

/// Provider cung cấp `ClassroomsRepository` cho toàn bộ phân hệ Lớp học.
final classroomsRepositoryProvider = Provider<ClassroomsRepository>(
  (ref) => ClassroomsRepository(ref.watch(apiClientProvider)),
);

/// Repository đóng gói toàn bộ API của không gian Lớp học (`/api/classrooms/*`):
/// - Danh sách lớp, tham gia lớp, tạo/cập nhật lớp, đổi mã mời, tùy chỉnh giao diện.
/// - Bảng tin thông báo, tài liệu PDF, thành viên & lời mời Gmail.
/// - Bài tập TOEIC/PDF, nộp bài PDF, xem chi tiết bài nộp và chấm điểm/nhận xét.
class ClassroomsRepository {
  ClassroomsRepository(this._api);

  final ApiClient _api;

  // ===== Danh sách & thông tin lớp =====

  Future<List<Map<String, dynamic>>> myClassrooms() async =>
      ApiClient.listData(await _api.get('/classrooms/mine'));

  Future<void> joinClassroom(String classCode) async {
    await _api.post('/classrooms/join', data: {'classCode': classCode});
  }

  Future<void> createClassroom({
    required String className,
    String description = '',
  }) async {
    await _api.post(
      '/classrooms',
      data: {'className': className, 'description': description},
    );
  }

  Future<void> updateClassroom(
    String classroomId, {
    required String className,
    String description = '',
  }) async {
    await _api.put(
      '/classrooms/$classroomId',
      data: {'className': className, 'description': description},
    );
  }

  Future<void> updateAppearance(
    String classroomId, {
    required String themeColor,
    String? bannerUrl,
  }) async {
    await _api.patch(
      '/classrooms/$classroomId/appearance',
      data: {'themeColor': themeColor, 'bannerUrl': bannerUrl},
    );
  }

  Future<String> uploadBannerImage({
    required Uint8List bytes,
    required String filename,
    required String classroomId,
  }) async {
    final res = ApiClient.mapData(
      await _api.upload('/media/upload', {
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        'folder': 'classrooms/$classroomId/banners',
        'privateExamMedia': false,
      }),
    );
    return (res['url'] ?? '').toString();
  }

  Future<void> rotateJoinCode(String classroomId) async {
    await _api.post('/classrooms/$classroomId/join-code/rotate');
  }

  // ===== Bảng tin & Lời mời =====

  Future<void> createAnnouncement(
    String classroomId, {
    required String title,
    required String content,
  }) async {
    await _api.post(
      '/classrooms/$classroomId/announcements',
      data: {'title': title, 'content': content},
    );
  }

  Future<void> inviteMembers(
    String classroomId, {
    required List<String> emails,
    String message = '',
  }) async {
    await _api.post(
      '/classrooms/$classroomId/invitations',
      data: {'emails': emails, 'message': message},
    );
  }

  // ===== Thành viên =====

  Future<List<Map<String, dynamic>>> getMembers(
    String classroomId, {
    String? status,
  }) async => ApiClient.listData(
    await _api.get(
      '/classrooms/$classroomId/members',
      query: status == null ? null : {'status': status},
    ),
  );

  Future<void> updateMemberStatus(
    String classroomId,
    String memberId,
    String status,
  ) async {
    await _api.patch(
      '/classrooms/$classroomId/members/$memberId',
      data: {'status': status},
    );
  }

  // ===== Tài liệu PDF =====

  Future<List<Map<String, dynamic>>> getMaterials(String classroomId) async =>
      ApiClient.listData(await _api.get('/classrooms/$classroomId/materials'));

  Future<Map<String, dynamic>> uploadMaterial(
    String classroomId, {
    required String title,
    required Uint8List bytes,
    required String filename,
    bool notify = true,
    bool assignmentAttachment = false,
  }) async => ApiClient.mapData(
    await _api.upload('/classrooms/$classroomId/materials', {
      'title': title,
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'notify': notify,
      'assignmentAttachment': assignmentAttachment,
    }),
  );

  Future<void> deleteMaterial(String classroomId, String materialId) async {
    await _api.delete('/classrooms/$classroomId/materials/$materialId');
  }

  Future<List<int>> getPrivateBytes(String path) => _api.getBytes(path);

  Future<String?> getDownloadUrl(String path) async {
    final res = ApiClient.mapData(await _api.get(path));
    final url = res['url']?.toString();
    return (url != null && url.isNotEmpty) ? url : null;
  }

  // ===== Bài tập & Chấm điểm =====

  Future<List<Map<String, dynamic>>> getAssignments(String classroomId) async =>
      ApiClient.listData(
        await _api.get('/classrooms/$classroomId/assignments'),
      );

  Future<List<Map<String, dynamic>>> getAssignableTests(
    String classroomId, {
    int page = 1,
    int size = 100,
  }) async => ApiClient.listData(
    await _api.get(
      '/exam/classrooms/$classroomId/tests/assignable',
      query: {'numberPage': page, 'sizeOfPage': size},
    ),
  );

  Future<void> createAssignment(
    String classroomId,
    Map<String, dynamic> data,
  ) async {
    await _api.post('/classrooms/$classroomId/assignments', data: data);
  }

  Future<void> updateAssignment(
    String assignmentId,
    Map<String, dynamic> data,
  ) async {
    await _api.patch('/classrooms/assignments/$assignmentId', data: data);
  }

  Future<void> deleteAssignment(String assignmentId) async {
    await _api.delete('/classrooms/assignments/$assignmentId');
  }

  Future<void> submitPdfAssignment(
    String assignmentId, {
    required Uint8List bytes,
    required String filename,
    String note = '',
  }) async {
    await _api.upload('/classrooms/assignments/$assignmentId/pdf-submissions', {
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'note': note,
    });
  }

  Future<dynamic> getAssignmentSubmissions(
    String assignmentId, {
    String sortBy = 'score',
    String direction = 'DESC',
  }) => _api.get(
    '/classrooms/assignments/$assignmentId/submissions',
    query: {'sortBy': sortBy, 'direction': direction},
  );

  Future<Map<String, dynamic>> getAssignmentSummary(String assignmentId) async =>
      ApiClient.mapData(
        await _api.get('/classrooms/assignments/$assignmentId/summary'),
      );

  Future<List<Map<String, dynamic>>> getClassroomTests(
    String classroomId, {
    int page = 1,
    int size = 50,
  }) async => ApiClient.listData(
    await _api.get(
      '/classrooms/$classroomId/tests',
      query: {'numberPage': page, 'sizeOfPage': size},
    ),
  );

  Future<List<Map<String, dynamic>>> getPublishedCatalogTests({
    int page = 1,
    int size = 50,
  }) async => ApiClient.listData(
    await _api.get(
      '/exam/list',
      query: {'numberPage': page, 'sizeOfPage': size, 'status': 'PUBLISHED'},
    ),
  );

  Future<void> saveExamSubmissionFeedback(
    String resultId,
    String comment,
  ) async {
    await _api.patch(
      '/classrooms/assignments/submissions/$resultId/feedback',
      data: {'comment': comment},
    );
  }

  Future<void> savePdfSubmissionFeedback(
    String submissionId, {
    required int? score,
    required String comment,
  }) async {
    await _api.patch(
      '/classrooms/assignments/pdf-submissions/$submissionId/feedback',
      data: {'score': score, 'comment': comment},
    );
  }
}
