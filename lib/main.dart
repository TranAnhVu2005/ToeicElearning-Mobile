import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';

/// Điểm khởi chạy chính của ứng dụng TOEIC Learning Mobile.
/// Khởi tạo Flutter binding, định dạng ngày tháng `vi_VN`, nạp `.env` (nếu có) và gắn widget gốc.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('vi_VN');
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // Cho phép chạy thuần bằng `--dart-define=API_BASE_URL=.../api` mà không bắt buộc có file `.env`.
  }
  runApp(const ToeicLearningApp());
}
