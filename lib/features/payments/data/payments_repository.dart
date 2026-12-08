import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final paymentsRepositoryProvider = Provider(
  (ref) => PaymentsRepository(ref.watch(apiClientProvider)),
);

/// Repository làm việc với cổng thanh toán PayOS (mua đề VIP, đồng bộ trạng thái và lịch sử giao dịch).
class PaymentsRepository {
  const PaymentsRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> checkoutVip(String testId) async =>
      ApiClient.mapData(
        await _api.post('/payments/vip/checkout', data: {'testId': testId}),
      );

  Future<Map<String, dynamic>> status(String txnRef) async =>
      ApiClient.mapData(await _api.get('/payments/me/$txnRef'));

  /// Lấy danh sách giao dịch PayOS của người dùng hiện tại theo `ApiPage`.
  Future<ApiPage> history({int page = 1, int size = 10}) async =>
      ApiClient.pageData(
        await _api.get('/payments/me', query: {'page': page, 'size': size}),
      );
}
