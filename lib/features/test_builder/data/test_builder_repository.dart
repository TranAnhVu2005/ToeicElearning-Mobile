import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

/// Provider cung cấp `TestBuilderRepository` cho trình soạn thảo đề thi (Admin & Lớp học).
final testBuilderRepositoryProvider = Provider<TestBuilderRepository>(
  (ref) => TestBuilderRepository(ref.watch(apiClientProvider)),
);

/// Repository đóng gói các API tạo, chỉnh sửa, xuất bản, tải media và quản lý đề riêng của lớp học.
class TestBuilderRepository {
  TestBuilderRepository(this._api);

  final ApiClient _api;

  String _basePath(String? classroomId) =>
      classroomId == null ? '/exam' : '/classrooms/$classroomId/tests';

  Future<Map<String, dynamic>> getTest({
    required String testId,
    String? classroomId,
  }) async {
    final path = classroomId == null
        ? '/exam/admin/$testId'
        : '${_basePath(classroomId)}/$testId';
    return ApiClient.mapData(await _api.get(path));
  }

  Future<String> createTest({
    required Map<String, dynamic> data,
    String? classroomId,
  }) async {
    final response = await _api.post(
      '${_basePath(classroomId)}${classroomId == null ? '/create' : ''}',
      data: data,
    );
    return '${response is Map ? (response['data'] ?? response['testId'] ?? '') : response}'
        .replaceAll('"', '')
        .trim();
  }

  Future<void> updateTest({
    required String testId,
    required Map<String, dynamic> data,
    String? classroomId,
  }) async {
    final path = classroomId == null
        ? '/exam/update/$testId'
        : '${_basePath(classroomId)}/$testId';
    await _api.put(path, data: data);
  }

  Future<void> publishTest({
    required String testId,
    String? classroomId,
  }) async {
    await _api.patch('${_basePath(classroomId)}/$testId/publish');
  }

  Future<Map<String, dynamic>> uploadMediaBytes({
    required Uint8List bytes,
    required String filename,
    required String folder,
    required bool privateExamMedia,
  }) async => ApiClient.mapData(
    await _api.upload('/media/upload', {
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'folder': folder,
      'privateExamMedia': privateExamMedia,
    }),
  );

  Future<List<Map<String, dynamic>>> classroomTests(
    String classroomId, {
    int page = 1,
    int size = 100,
  }) async => ApiClient.listData(
    await _api.get(
      _basePath(classroomId),
      query: {'numberPage': page, 'sizeOfPage': size},
    ),
  );

  Future<void> deleteClassroomTest(String classroomId, String testId) async {
    await _api.delete('${_basePath(classroomId)}/$testId');
  }
}
