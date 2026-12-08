import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Cấu hình biến môi trường khi build/chạy ứng dụng.
/// Ưu tiên đọc từ `--dart-define` theo chuẩn bảo mật, chỉ fallback sang `.env` khi phát triển cục bộ.
abstract final class Env {
  static const String _defineApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );
  static const String _defineGoogleClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  /// URL gốc của Spring Boot REST API (bắt buộc kết thúc bằng `/api`).
  static String get apiBaseUrl {
    if (_defineApiBaseUrl.trim().isNotEmpty) {
      return _defineApiBaseUrl.trim();
    }
    return (dotenv.isInitialized ? dotenv.env['API_BASE_URL'] : null) ?? '';
  }

  /// OAuth Server Client ID của Google để lấy `idToken` gửi xác thực lên backend.
  static String get googleServerClientId {
    if (_defineGoogleClientId.trim().isNotEmpty) {
      return _defineGoogleClientId.trim();
    }
    return (dotenv.isInitialized
            ? dotenv.env['GOOGLE_SERVER_CLIENT_ID']
            : null) ??
        '';
  }

  /// Kiểm tra hợp lệ `API_BASE_URL` trước khi khởi tạo `DioClient`.
  static String get validatedApiBaseUrl {
    final value = apiBaseUrl.trim();
    if (value.isEmpty) {
      throw StateError(
        'Thiếu API_BASE_URL. Hãy cấu hình qua --dart-define=API_BASE_URL=.../api hoặc file .env.',
      );
    }
    if (!value.endsWith('/api')) {
      throw StateError('API_BASE_URL phải bao gồm hậu tố /api.');
    }
    return value;
  }
}
