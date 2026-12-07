import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final examRepositoryProvider = Provider(
  (ref) => ExamRepository(ref.watch(apiClientProvider)),
);

class ExamRepository {
  const ExamRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> detail(String testId) async =>
      ApiClient.mapData(await _api.get('/exam/$testId'));

  Future<Map<String, dynamic>> part(String testId, int part) async =>
      ApiClient.mapData(await _api.get('/exam/$testId/parts/$part'));

  Future<Map<String, dynamic>> start({
    required String testId,
    required String mode,
    List<int>? partNumbers,
    String? sourceResultId,
    String? assignmentId,
    int? durationLimitMinutes,
  }) async => ApiClient.mapData(await _api.post('/exam/sessions', data: {
        'testId': testId,
        'mode': mode,
        'partNumbers': partNumbers,
        'assignmentId': assignmentId,
        'sourceResultId': sourceResultId,
        'restartActive': false,
        'durationLimitMinutes': durationLimitMinutes,
      }));

  Future<Map<String, dynamic>> saveAnswers(
    String id,
    List<Map<String, dynamic>> answers,
  ) async => ApiClient.mapData(await _api.patch('/exam/sessions/$id/answers', data: {'answers': answers}));

  Future<void> cancel(String id) async => _api.delete('/exam/sessions/$id');
  Future<Map<String, dynamic>> submit(Map<String, dynamic> body) async =>
      ApiClient.mapData(await _api.post('/exam/submit', data: body));
}
