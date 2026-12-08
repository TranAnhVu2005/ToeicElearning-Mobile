import 'package:dio/dio.dart';
import 'package:flutter/services.dart';

/// Tiện ích chuyển đổi ngoại lệ mạng / API thành thông báo tiếng Việt thân thiện cho người dùng,
/// tránh hiển thị trực tiếp `e.toString()` hoặc stack trace kỹ thuật lên giao diện.
String parseApiError(
  Object error, {
  String fallback = 'Đã xảy ra lỗi. Vui lòng thử lại.',
}) {
  if (error is DioException) {
    final status = error.response?.statusCode;
    final data = error.response?.data;

    // Ưu tiên lấy thông điệp chuẩn từ ApiResponse.message của backend Spring Boot.
    if (data is Map) {
      final code = data['code'];
      final message = data['message']?.toString().trim() ?? '';
      if (status == 403 && code == 2009) {
        return message.isNotEmpty
            ? message
            : 'Tài khoản của bạn đã bị khóa, vui lòng liên hệ quản trị viên.';
      }
      if (message.isNotEmpty) {
        return message;
      }
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Kết nối tới máy chủ quá thời gian chờ. Vui lòng thử lại.';
      case DioExceptionType.connectionError:
        return 'Không thể kết nối máy chủ. Vui lòng kiểm tra mạng và địa chỉ API.';
      case DioExceptionType.cancel:
        return 'Yêu cầu đã bị hủy.';
      case DioExceptionType.badCertificate:
        return 'Chứng chỉ bảo mật kết nối không hợp lệ.';
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
      default:
        break;
    }

    return switch (status) {
      400 => 'Dữ liệu gửi lên chưa hợp lệ.',
      401 => 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
      403 => 'Bạn không có quyền thực hiện thao tác này.',
      404 => 'Không tìm thấy dữ liệu yêu cầu.',
      413 => 'Tệp tải lên vượt quá dung lượng cho phép.',
      429 => 'Bạn thao tác quá nhanh. Vui lòng chờ ít phút rồi thử lại.',
      final s when s != null && s >= 500 =>
        'Máy chủ đang gặp sự cố tạm thời ($s). Vui lòng thử lại sau.',
      _ => fallback,
    };
  }

  if (error is PlatformException) {
    final detail = '${error.code} ${error.message ?? ''} ${error.details ?? ''}';
    if (detail.contains('ApiException: 10') ||
        detail.contains('DEVELOPER_ERROR')) {
      return 'Cấu hình Google Sign-In chưa khớp (ApiException: 10). Kiểm tra Android Client ID (Package name + SHA-1) và Web Client ID cùng Project trên Google Cloud.';
    }
    if (detail.contains('ApiException: 7') ||
        detail.contains('network_error')) {
      return 'Lỗi kết nối mạng khi đăng nhập Google. Vui lòng thử lại.';
    }
    if (detail.contains('ApiException: 12500') ||
        detail.contains('sign_in_failed')) {
      return 'Đăng nhập Google thất bại (12500). Kiểm tra tài khoản trong mục Test users trên Google Cloud hoặc Google Play Services.';
    }
    final msg = (error.message ?? '').trim();
    if (msg.isNotEmpty) return msg;
  }
  if (error is FormatException) {
    return 'Dữ liệu phản hồi từ máy chủ không đúng định dạng.';
  }
  if (error is StateError) {
    return error.message;
  }
  return fallback;
}
