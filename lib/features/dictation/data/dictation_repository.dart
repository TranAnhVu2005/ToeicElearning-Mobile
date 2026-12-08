import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final dictationRepositoryProvider = Provider(
  (ref) => DictationRepository(ref.watch(apiClientProvider)),
);

/// Repository tải nội dung nghe chép chính tả (`GET /api/exam/{testId}/dictation`).
class DictationRepository {
  const DictationRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> getDictation(String testId) async =>
      ApiClient.mapData(await _api.get('/exam/$testId/dictation'));
}
