import 'package:dio/dio.dart';

import '../config/env.dart';
import '../storage/secure_token_storage.dart';

typedef SessionExpiredCallback = void Function(bool accountLocked);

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

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this.storage);
  final SecureTokenStorage storage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final publicPaths = {'/auth/login', '/auth/register', '/auth/google'};
    if (!publicPaths.contains(options.path)) {
      final token = await storage.read();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }
}

class _SessionInterceptor extends Interceptor {
  _SessionInterceptor(this.storage, this.onExpired);
  final SecureTokenStorage storage;
  final SessionExpiredCallback onExpired;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final status = err.response?.statusCode;
    final data = err.response?.data;
    final code = data is Map ? data['code'] : null;
    if (status == 401 || (status == 403 && code == 2009)) {
      storage.clear();
      onExpired(status == 403 && code == 2009);
    }
    handler.next(err);
  }
}
