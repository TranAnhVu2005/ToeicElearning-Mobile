import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Lưu trữ JWT access token an toàn trong Keystore (Android) / Keychain (iOS).
/// Tuyệt đối không lưu token trong `SharedPreferences` hay file thuần.
class SecureTokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'jwt_access_token';
  final FlutterSecureStorage _storage;

  Future<String?> read() => _storage.read(key: _key);
  Future<void> write(String token) => _storage.write(key: _key, value: token);
  Future<void> clear() => _storage.delete(key: _key);
}
