import 'package:dio/dio.dart';

import '../config/env.dart';
import '../storage/secure_token_storage.dart';

typedef SessionExpiredCallback = void Function(bool accountLocked);

/// Cấu hình Dio HTTP client dùng chung cho toàn bộ ứng dụng,
/// tự động gắn JWT Bearer (trừ các endpoint đăng nhập/đăng ký) và xử lý hết hạn phiên.
class DioClient {
  DioClient({
    required SecureTokenStorage tokenStorage,
    required SessionExpiredCallback onSessionExpired,
  }) : dio = Dio(
         BaseOptions(
           baseUrl: Env.validatedApiBaseUrl,
           connectTimeout: const Duration(seconds: 20),
           receiveTimeout: const Duration(seconds: 30),
           sendTimeout: const Duration(seconds: 30),
         ),
       ) {
    dio.interceptors.add(_AuthInterceptor(tokenStorage));
    dio.interceptors.add(_SessionInterceptor(tokenStorage, onSessionExpired));
  }

  final Dio dio;
}

const _publicAuthPaths = {'/auth/login', '/auth/register', '/auth/google'};

String _normalizePath(String path) {
  final clean = path.split('?').first.trim();
  return clean.startsWith('/') ? clean : '/$clean';
}

/// Interceptor tự động đính kèm `Authorization: Bearer <token>` từ `flutter_secure_storage`.
/// Không đính kèm token vào các route `/auth/login`, `/auth/register`, `/auth/google` theo quy tắc bảo mật.
class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this.storage);
  final SecureTokenStorage storage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final normalized = _normalizePath(options.path);
    if (!_publicAuthPaths.contains(normalized)) {
      final token = await storage.read();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }
}

/// Interceptor lắng nghe lỗi `401` (JWT hết hạn/thu hồi) hoặc `403` với mã `2009` (`USER_ACCOUNT_LOCKED`).
/// Khi gặp lỗi này trên các API đã xác thực, xóa token lưu trữ và kích hoạt chuyển hướng về `/login`.
class _SessionInterceptor extends Interceptor {
  _SessionInterceptor(this.storage, this.onExpired);
  final SecureTokenStorage storage;
  final SessionExpiredCallback onExpired;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final normalized = _normalizePath(err.requestOptions.path);
    final status = err.response?.statusCode;
    final data = err.response?.data;
    final code = data is Map ? data['code'] : null;

    // Không kích hoạt chuyển hướng nếu chính request đăng nhập/đăng ký đang trả lỗi 403/2009.
    if (!_publicAuthPaths.contains(normalized) &&
        (status == 401 || (status == 403 && code == 2009))) {
      await storage.clear();
      onExpired(status == 403 && code == 2009);
    }
    handler.next(err);
  }
}
