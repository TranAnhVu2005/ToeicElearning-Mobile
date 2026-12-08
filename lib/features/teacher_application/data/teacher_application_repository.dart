import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final teacherApplicationRepositoryProvider = Provider(
  (ref) => TeacherApplicationRepository(ref.watch(apiClientProvider)),
);

/// Repository gửi và tra cứu hồ sơ đăng ký trở thành Giáo viên (`/api/teacher-applications`).
class TeacherApplicationRepository {
  const TeacherApplicationRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> submit(String statement) async =>
      ApiClient.mapData(await _api.post('/teacher-applications', data: {'statement': statement}));

  Future<Map<String, dynamic>> mine() async {
    final value = await _api.get('/teacher-applications/me');
    if (value is Map && value['data'] == null) return {};
    return ApiClient.mapData(value);
  }
}
