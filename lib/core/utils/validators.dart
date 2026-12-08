/// Tập hợp các bộ kiểm tra hợp lệ đầu vào dùng chung cho các biểu mẫu (Auth, Hồ sơ, Quản trị).
abstract final class Validators {
  static final email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final phone = RegExp(r'^0[0-9]{9}$');

  static String? required(String value) =>
      value.trim().isEmpty ? 'Vui lòng nhập đầy đủ thông tin.' : null;

  static String? emailAddress(String value) =>
      email.hasMatch(value.trim()) ? null : 'Email không hợp lệ.';

  static String? phoneNumber(String value) => phone.hasMatch(value.trim())
      ? null
      : 'Số điện thoại phải gồm 10 chữ số và bắt đầu bằng 0.';

  static String? password(String value) {
    if (value.length < 6) {
      return 'Mật khẩu phải có ít nhất 6 ký tự.';
    }
    if (value.length > 100) {
      return 'Mật khẩu không được vượt quá 100 ký tự.';
    }
    return null;
  }
}
