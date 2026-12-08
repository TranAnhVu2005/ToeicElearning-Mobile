import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final coursesRepositoryProvider = Provider(
  (ref) => CoursesRepository(ref.watch(apiClientProvider)),
);

/// Repository làm việc với thư viện đề thi công khai, chi tiết quyền truy cập và bình luận đề thi.
class CoursesRepository {
  const CoursesRepository(this._api);
  final ApiClient _api;

  /// Lấy danh sách đề thi công khai có phân trang, hỗ trợ lọc `category`, `isVip`, từ khóa và sắp xếp.
  Future<ApiPage> catalog({
    int page = 1,
    int size = 10,
    String category = 'ALL',
    bool? isVip,
    String keyword = '',
    String sortBy = 'createdAt',
    String direction = 'DESC',
  }) async => ApiClient.pageData(
    await _api.get(
      '/exam/list',
      query: {
        'numberPage': page,
        'sizeOfPage': size,
        'category': category,
        'isVip': ?isVip,
        if (keyword.isNotEmpty) 'keyWord': keyword,
        'sortBy': sortBy,
        'direction': direction,
      },
    ),
  );

  /// Lấy tối đa `size` đề thi nổi bật hiển thị ở mục NEWS trên Trang chủ.
  Future<List<Map<String, dynamic>>> featured({int size = 2}) async =>
      ApiClient.listData(
        await _api.get(
          '/exam/list',
          query: {'numberPage': 1, 'sizeOfPage': size, 'category': 'ALL'},
        ),
      );

  Future<Map<String, dynamic>> access(String testId) async =>
      ApiClient.mapData(await _api.get('/exam/$testId/access'));

  Future<Map<String, dynamic>> detail(String testId) async =>
      ApiClient.mapData(await _api.get('/exam/$testId'));

  Future<List<Map<String, dynamic>>> comments(String testId) async =>
      ApiClient.listData(await _api.get('/exam/$testId/comments'));

  Future<Map<String, dynamic>> addComment(
    String testId,
    String content,
  ) async => ApiClient.mapData(
    await _api.post('/exam/$testId/comments', data: {'content': content}),
  );

  Future<Map<String, dynamic>> updateComment(String id, String content) async =>
      ApiClient.mapData(
        await _api.put('/exam/comments/$id', data: {'content': content}),
      );

  Future<void> deleteComment(String id) async =>
      _api.delete('/exam/comments/$id');
}
