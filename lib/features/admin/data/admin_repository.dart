import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

/// Provider cung cấp `AdminRepository` cho toàn bộ các màn hình thuộc phân hệ Quản trị (`ROLE_ADMIN`).
final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(apiClientProvider)),
);

/// Repository đóng gói toàn bộ API dành cho Quản trị viên:
/// - Thống kê dashboard & nhật ký kiểm toán (`/admin/metrics/*`, `/admin/audit-events`).
/// - Quản lý người dùng & khóa/mở khóa tài khoản (`/admin/users`, `/admin/changestatus`).
/// - Quản lý đề thi hệ thống (`/exam/admin/list`, `/exam/update/*/metadata`, `/exam/*/publish|draft`, `/exam/delete/*`).
/// - Đối soát giao dịch PayOS (`/admin/payments/*`) và duyệt hồ sơ giáo viên (`/admin/teacher-applications/*`).
class AdminRepository {
  AdminRepository(this._api);

  final ApiClient _api;

  // ===== Dashboard & Audit =====

  Future<Map<String, dynamic>> overviewMetrics() async =>
      ApiClient.mapData(await _api.get('/admin/metrics/overview'));

  Future<List<Map<String, dynamic>>> testMetrics(
    Map<String, dynamic> query,
  ) async =>
      ApiClient.listData(await _api.get('/admin/metrics/tests', query: query));

  Future<List<Map<String, dynamic>>> activityMetrics(
    Map<String, dynamic> query,
  ) async => ApiClient.listData(
    await _api.get('/admin/metrics/activity', query: query),
  );

  Future<List<Map<String, dynamic>>> monthlyActivity(int months) async =>
      ApiClient.listData(
        await _api.get(
          '/admin/metrics/activity/monthly',
          query: {'months': months},
        ),
      );

  Future<dynamic> auditEvents({required int page, int size = 20}) =>
      _api.get('/admin/audit-events', query: {'page': page, 'size': size});

  // ===== Người dùng =====

  Future<dynamic> users({
    required int page,
    int size = 20,
    String keyword = '',
    String sortBy = 'createdAt',
    String direction = 'DESC',
  }) => _api.get(
    '/admin/users',
    query: {
      'numberPage': page,
      'sizeOfPage': size,
      'keyWord': keyword,
      'sortBy': sortBy,
      'direction': direction,
    },
  );

  Future<dynamic> changeUserLock(String userId, {required bool isLocked}) =>
      _api.patch(
        '/admin/changestatus',
        data: {'userId': userId, 'isLocked': isLocked},
      );

  // ===== Đề thi hệ thống =====

  Future<dynamic> adminTests({
    required int page,
    int size = 20,
    String keyword = '',
    String? status,
    String sortBy = 'createdAt',
    String direction = 'DESC',
  }) => _api.get(
    '/exam/admin/list',
    query: {
      'numberPage': page,
      'sizeOfPage': size,
      'keyWord': keyword,
      'status': status,
      'sortBy': sortBy,
      'direction': direction,
    },
  );

  Future<Map<String, dynamic>> uploadMediaFile({
    required String filePath,
    required String filename,
    required String folder,
    bool privateExamMedia = false,
  }) async => ApiClient.mapData(
    await _api.upload('/media/upload', {
      'file': await MultipartFile.fromFile(filePath, filename: filename),
      'folder': folder,
      'privateExamMedia': privateExamMedia,
    }),
  );

  Future<dynamic> updateTestMetadata(String id, Map<String, dynamic> data) =>
      _api.patch('/exam/update/$id/metadata', data: data);

  Future<dynamic> setTestPublished(String id, {required bool publish}) =>
      _api.patch('/exam/$id/${publish ? 'publish' : 'draft'}');

  Future<dynamic> deleteTest(String id) => _api.delete('/exam/delete/$id');

  // ===== Giao dịch PayOS =====

  Future<dynamic> payments({
    required int page,
    int size = 20,
    String? status,
    String? productType,
    String? keyword,
    String? from,
    String? to,
  }) => _api.get(
    '/admin/payments',
    query: {
      if (status != null) 'status': status,
      if (productType != null) 'productType': productType,
      if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
      if (from != null) 'from': from,
      if (to != null) 'to': to,
      'page': page,
      'size': size,
    },
  );

  Future<Map<String, dynamic>> paymentDetail(String id) async =>
      ApiClient.mapData(await _api.get('/admin/payments/$id'));

  // ===== Hồ sơ Giáo viên =====

  Future<dynamic> teacherApplications({
    required int page,
    int size = 20,
    String? status,
  }) => _api.get(
    '/admin/teacher-applications',
    query: {
      if (status != null) 'status': status,
      'page': page,
      'size': size,
    },
  );

  Future<dynamic> approveTeacherApplication(String id) =>
      _api.patch('/admin/teacher-applications/$id/approve');

  Future<dynamic> rejectTeacherApplication(String id, String reason) =>
      _api.patch(
        '/admin/teacher-applications/$id/reject',
        data: {'reason': reason},
      );
}
