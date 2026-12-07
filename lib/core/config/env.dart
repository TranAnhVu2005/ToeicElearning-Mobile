import 'package:flutter_dotenv/flutter_dotenv.dart';

abstract final class Env {
  static String get apiBaseUrl => dotenv.env['API_BASE_URL'] ?? '';
  static String get googleServerClientId =>
      dotenv.env['GOOGLE_SERVER_CLIENT_ID'] ?? '';

  static String get validatedApiBaseUrl {
    final value = apiBaseUrl.trim();
    if (value.isEmpty) {
      throw StateError('Thiếu API_BASE_URL trong file .env.');
    }
    if (!value.endsWith('/api')) {
      throw StateError('API_BASE_URL phải bao gồm hậu tố /api.');
    }
    return value;
  }
}
