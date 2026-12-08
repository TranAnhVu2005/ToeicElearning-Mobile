import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final examRepositoryProvider = Provider(
  (ref) => ExamRepository(ref.watch(apiClientProvider)),
);

/// Repository xử lý phòng thi TOEIC: tải chi tiết đề, tạo/khôi phục `ExamSession`,
/// lưu nháp câu trả lời tuần tự, hủy phiên khi thoát và nộp bài idempotent.
class ExamRepository {
  const ExamRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> detail(String testId) async =>
      ApiClient.mapData(await _api.get('/exam/$testId'));

  /// Khởi tạo mới hoặc tự động khôi phục phiên `ACTIVE` (`restartActive: false`).
  Future<Map<String, dynamic>> start({
    required String testId,
    List<int>? partNumbers,
    List<String>? questionIds,
    String? sourceResultId,
    String? assignmentId,
    bool restartActive = false,
  }) async {
    final body = <String, dynamic>{
      'testId': testId,
      'restartActive': restartActive,
    };
    if (partNumbers != null && partNumbers.isNotEmpty) {
      body['partNumbers'] = partNumbers;
    }
    if (questionIds != null && questionIds.isNotEmpty) {
      body['questionIds'] = questionIds;
    }
    if (assignmentId != null) body['assignmentId'] = assignmentId;
    if (sourceResultId != null) body['sourceResultId'] = sourceResultId;
    return ApiClient.mapData(await _api.post('/exam/sessions', data: body));
  }

  /// Đồng bộ hàng đợi đáp án nháp lên server.
  Future<Map<String, dynamic>> saveAnswers(
    String id,
    List<Map<String, dynamic>> answers,
  ) async => ApiClient.mapData(
    await _api.patch('/exam/sessions/$id/answers', data: {'answers': answers}),
  );

  /// Hủy bỏ phiên làm bài (`CANCELLED`) và xóa nháp trên server khi người dùng xác nhận thoát.
  Future<void> cancel(String id) async => _api.delete('/exam/sessions/$id');

  /// Nộp bài thi với `submissionKey` (UUID v4) để chống nộp trùng lặp khi retry.
  Future<Map<String, dynamic>> submit(Map<String, dynamic> body) async =>
      ApiClient.mapData(await _api.post('/exam/submit', data: body));
}
