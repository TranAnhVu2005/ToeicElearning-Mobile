/// Tiện ích đọc đúng vai trò tài khoản từ hồ sơ `UserResponseDTO` (`role`: `ROLE_USER` / `ROLE_TEACHER` / `ROLE_ADMIN`),
/// tránh dùng `.toString().contains(...)` trên toàn bộ map thông tin người dùng.
abstract final class RoleUtils {
  static String extractRole(Map<String, dynamic>? user) {
    if (user == null) return '';
    return (user['role'] ?? '').toString().trim().toUpperCase();
  }

  static bool isAdmin(Map<String, dynamic>? user) =>
      extractRole(user) == 'ROLE_ADMIN';

  static bool isTeacher(Map<String, dynamic>? user) =>
      extractRole(user) == 'ROLE_TEACHER';

  static bool isStaff(Map<String, dynamic>? user) {
    final role = extractRole(user);
    return role == 'ROLE_ADMIN' || role == 'ROLE_TEACHER';
  }
}
