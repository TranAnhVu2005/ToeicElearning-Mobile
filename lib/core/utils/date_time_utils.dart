import 'package:intl/intl.dart';

/// Tiện ích xử lý ngày giờ và tiền tệ VND theo chuẩn múi giờ nghiệp vụ Việt Nam (Asia/Ho_Chi_Minh, UTC+7).
/// Lưu ý: Không fallback sang múi giờ cục bộ của thiết bị khi chuỗi thời gian không hợp lệ.
abstract final class DateTimeUtils {
  static const Duration _vietnamOffset = Duration(hours: 7);

  /// Chuyển đổi chuỗi ISO từ backend (LocalDateTime không offset hoặc có offset) sang thời gian UTC+7.
  /// Trả về `null` nếu dữ liệu đầu vào rỗng hoặc không đúng định dạng.
  static DateTime? parseVietnamDateTime(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) {
      return raw.isUtc ? raw.add(_vietnamOffset) : raw;
    }
    final text = raw.toString().trim();
    if (text.isEmpty) return null;

    // Kiểm tra xem chuỗi có kèm múi giờ (Z hoặc +HH:mm / -HH:mm) hay là LocalDateTime trần từ Java.
    final hasExplicitZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(text);
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return null;

    if (hasExplicitZone) {
      return parsed.toUtc().add(_vietnamOffset);
    }
    // Backend cấu hình APP_BUSINESS_TIME_ZONE = Asia/Ho_Chi_Minh nên LocalDateTime trần đã là UTC+7.
    return DateTime(
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
      parsed.second,
      parsed.millisecond,
      parsed.microsecond,
    );
  }

  /// Lấy thời gian hiện tại theo múi giờ Việt Nam (UTC+7).
  static DateTime nowInVietnam() => DateTime.now().toUtc().add(_vietnamOffset);

  /// Kiểm tra hiện tại có đang nằm trong khung giờ hỗ trợ (08:00 - 21:00 hằng ngày, UTC+7) hay không.
  static bool isWithinSupportHours() {
    final now = nowInVietnam();
    return now.hour >= 8 && now.hour < 21;
  }

  /// Định dạng ngày giờ đầy đủ theo chuẩn Việt Nam (`dd/MM/yyyy HH:mm`).
  static String formatDateTime(dynamic raw, {String fallback = '—'}) {
    final dt = parseVietnamDateTime(raw);
    if (dt == null) return fallback;
    return DateFormat('dd/MM/yyyy HH:mm', 'vi_VN').format(dt);
  }

  /// Định dạng ngày tháng theo chuẩn Việt Nam (`dd/MM/yyyy`).
  static String formatDate(dynamic raw, {String fallback = '—'}) {
    final dt = parseVietnamDateTime(raw);
    if (dt == null) return fallback;
    return DateFormat('dd/MM/yyyy', 'vi_VN').format(dt);
  }

  /// Định dạng ngày gửi lên API (`yyyy-MM-dd`).
  static String formatApiDate(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date);

  /// Định dạng số tiền VND (ví dụ: `199.000 đ`). Xử lý an toàn cả `num` và `String`.
  static String formatVnd(dynamic value, {String fallback = '0 đ'}) {
    if (value == null) return fallback;
    final num? parsed = value is num
        ? value
        : num.tryParse(value.toString().trim());
    if (parsed == null) return fallback;
    return '${NumberFormat('#,##0', 'vi_VN').format(parsed.round())} đ';
  }
}
