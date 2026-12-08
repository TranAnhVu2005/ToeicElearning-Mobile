import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final notificationsRepositoryProvider = Provider(
  (ref) => NotificationsRepository(ref.watch(apiClientProvider)),
);

/// Repository quản lý hộp thư thông báo cá nhân (liệt kê, đếm chưa đọc, đánh dấu đọc, xóa).
class NotificationsRepository {
  const NotificationsRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> list({
    bool unreadOnly = false,
    String category = 'ALL',
    int page = 1,
    int size = 20,
  }) async => ApiClient.mapData(
    await _api.get(
      '/notifications/me',
      query: {
        'unreadOnly': unreadOnly,
        'category': category,
        'page': page,
        'size': size,
      },
    ),
  );

  Future<int> unreadCount() async =>
      ((ApiClient.mapData(await _api.get('/notifications/me/unread-count'))[
                  'unreadCount']
              as num?)
          ?.toInt() ??
      0);

  Future<void> markRead(String id) async => _api.patch('/notifications/$id/read');
  Future<void> markAllRead() async => _api.patch('/notifications/read-all');
  Future<void> delete(String id) async => _api.delete('/notifications/$id');
  Future<void> deleteRead() async => _api.delete('/notifications/read');
}
