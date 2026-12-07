import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_token_storage.dart';

/// Authentication and current-session operations only.
class AuthRepository {
  AuthRepository(this._client, this._storage);

  final DioClient _client;
  final SecureTokenStorage _storage;

  Future<Map<String, dynamic>> login(String identifier, String password) =>
      _authenticate('/auth/login', {
        'identifier': identifier,
        'userPassword': password,
      });

  Future<Map<String, dynamic>> register(Map<String, String> body) =>
      _authenticate('/auth/register', body);

  Future<Map<String, dynamic>> google(String idToken) =>
      _authenticate('/auth/google', {'idToken': idToken});

  Future<Map<String, dynamic>> _authenticate(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.dio.post(path, data: body);
    final data = _mapData(response.data);
    final token = data['accessToken'] as String?;
    if (token == null || token.isEmpty) {
      throw const FormatException('Phản hồi đăng nhập thiếu accessToken.');
    }
    await _storage.write(token);
    return data;
  }

  Future<Map<String, dynamic>> me() async =>
      _mapData((await _client.dio.get('/user/me')).data);

  Future<void> presence() async {
    await _client.dio.post('/user/presence');
  }

  static Map<String, dynamic> _mapData(dynamic value) {
    final data = value is Map && value['data'] is Map
        ? value['data']
        : value;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('Phản hồi API không hợp lệ.');
  }
}
