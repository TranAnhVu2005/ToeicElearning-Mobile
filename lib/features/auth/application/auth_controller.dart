import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_token_storage.dart';
import '../data/auth_repository.dart';

final secureTokenStorageProvider = Provider((ref) => SecureTokenStorage());
final sessionExpiredProvider = StateProvider<bool?>((ref) => null);
final dioClientProvider = Provider(
  (ref) => DioClient(
    tokenStorage: ref.watch(secureTokenStorageProvider),
    onSessionExpired: (locked) =>
        ref.read(sessionExpiredProvider.notifier).state = locked,
  ),
);
final authRepositoryProvider = Provider(
  (ref) => AuthRepository(
    ref.watch(dioClientProvider),
    ref.watch(secureTokenStorageProvider),
  ),
);

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<Map<String, dynamic>?>>((
      ref,
    ) {
      final controller = AuthController(
        ref.watch(authRepositoryProvider),
        ref.watch(secureTokenStorageProvider),
      );
      ref.listen(sessionExpiredProvider, (previous, expired) {
        if (expired != null) controller.signOut();
      });
      return controller;
    });

class AuthController extends StateNotifier<AsyncValue<Map<String, dynamic>?>> {
  AuthController(this._repository, this._storage)
    : super(const AsyncValue.loading()) {
    restore();
  }
  final AuthRepository _repository;
  final SecureTokenStorage _storage;

  Future<void> restore() async {
    state = const AsyncValue.loading();
    try {
      final token = await _storage.read();
      state = AsyncValue.data(token == null ? null : await _repository.me());
    } catch (error, stack) {
      state = AsyncValue.error(error, stack);
    }
  }

  Future<void> signIn(Future<Map<String, dynamic>> Function() action) async {
    state = const AsyncValue.loading();
    try {
      await action();
      state = AsyncValue.data(await _repository.me());
    } catch (error, stack) {
      state = AsyncValue.error(error, stack);
      rethrow;
    }
  }

  Future<void> refreshProfile() async {
    state = AsyncValue.data(await _repository.me());
  }

  Future<void> setProfile(Map<String, dynamic> profile) async {
    state = AsyncValue.data(profile);
  }

  Future<void> signOut() async {
    await _storage.clear();
    state = const AsyncValue.data(null);
  }
}
