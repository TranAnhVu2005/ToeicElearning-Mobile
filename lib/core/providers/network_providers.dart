import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import '../network/dio_client.dart';
import '../storage/secure_token_storage.dart';

final secureTokenStorageProvider = Provider((ref) => SecureTokenStorage());
final sessionExpiredProvider = StateProvider<bool?>((ref) => null);

final dioClientProvider = Provider(
  (ref) => DioClient(
    tokenStorage: ref.watch(secureTokenStorageProvider),
    onSessionExpired: (locked) =>
        ref.read(sessionExpiredProvider.notifier).state = locked,
  ),
);

final apiClientProvider = Provider(
  (ref) => ApiClient(ref.watch(dioClientProvider)),
);
