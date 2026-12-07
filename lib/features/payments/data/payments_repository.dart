import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers/network_providers.dart';

final paymentsRepositoryProvider = Provider(
  (ref) => PaymentsRepository(ref.watch(apiClientProvider)),
);

class PaymentsRepository {
  const PaymentsRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> checkoutVip(String testId) async =>
      ApiClient.mapData(await _api.post('/payments/vip/checkout', data: {'testId': testId}));

  Future<Map<String, dynamic>> status(String txnRef) async =>
      ApiClient.mapData(await _api.get('/payments/me/$txnRef'));

  Future<List<Map<String, dynamic>>> history({int page = 1}) async =>
      ApiClient.listData(await _api.get('/payments/me', query: {'page': page, 'size': 10}));
}
