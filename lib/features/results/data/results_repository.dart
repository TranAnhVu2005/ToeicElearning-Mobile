import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final resultsRepositoryProvider = Provider(
  (ref) => ResultsRepository(ref.watch(apiClientProvider)),
);

/// Repository tải chi tiết kết quả bài thi và lịch sử làm bài của người dùng.
class ResultsRepository {
  const ResultsRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> getResult(String id) async =>
      ApiClient.mapData(await _api.get('/exam/results/$id'));

  Future<List<Map<String, dynamic>>> history({String? testId}) async =>
      ApiClient.listData(await _api.get('/exam/history', query: {
        ...?(testId == null ? null : {'testId': testId}),
      }));
}
