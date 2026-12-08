import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/network_providers.dart';
import '../../../core/storage/secure_token_storage.dart';
import '../data/auth_repository.dart';

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(
    ref.watch(dioClientProvider),
    ref.watch(secureTokenStorageProvider),
  ),
);

/// Provider quản lý trạng thái đăng nhập toàn cục của người dùng (`null` = chưa đăng nhập).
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

/// Controller điều phối vòng đời phiên đăng nhập: khôi phục từ `flutter_secure_storage`,
/// đăng nhập/đăng ký, làm mới hồ sơ và đăng xuất.
class AuthController extends StateNotifier<AsyncValue<Map<String, dynamic>?>> {
  AuthController(this._repository, this._storage)
    : super(const AsyncValue.loading()) {
    restore();
  }

  final AuthRepository _repository;
  final SecureTokenStorage _storage;

  /// Khôi phục phiên đăng nhập khi khởi động app nếu đã có JWT hợp lệ trong secure storage.
  Future<void> restore() async {
    state = const AsyncValue.loading();
    try {
      final token = await _storage.read();
      state = AsyncValue.data(token == null ? null : await _repository.me());
    } catch (_) {
      // Nếu token cũ hết hạn hoặc không đọc được hồ sơ khi khởi động, đưa về trạng thái chưa đăng nhập.
      await _storage.clear();
      state = const AsyncValue.data(null);
    }
  }

  /// Thực hiện đăng nhập/đăng ký; nếu thất bại thì đặt lại trạng thái chưa đăng nhập
  /// để không làm kẹt toàn bộ ứng dụng ở `AsyncValue.error`.
  Future<void> signIn(Future<Map<String, dynamic>> Function() action) async {
    state = const AsyncValue.loading();
    try {
      await action();
      state = AsyncValue.data(await _repository.me());
    } catch (_) {
      state = const AsyncValue.data(null);
      rethrow;
    }
  }

  /// Tải lại hồ sơ từ server một cách an toàn, giữ nguyên dữ liệu cũ nếu gặp lỗi mạng.
  Future<void> refreshProfile() async {
    try {
      state = AsyncValue.data(await _repository.me());
    } catch (_) {
      // Giữ nguyên state hiện có khi làm mới nền không thành công.
    }
  }

  Future<void> setProfile(Map<String, dynamic> profile) async {
    state = AsyncValue.data(profile);
  }

  Future<void> signOut() async {
    await _storage.clear();
    state = const AsyncValue.data(null);
  }
}
