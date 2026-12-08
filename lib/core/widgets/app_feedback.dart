import 'package:flutter/material.dart';

import '../theme/editorial_colors.dart';

/// Phân loại mức độ thông báo nhanh theo hệ thiết kế Editorial.
enum FeedbackType { info, success, warning, error }

/// Tiện ích hiển thị thông báo nhanh (SnackBar/Toast 4 mức) và hộp thoại xác nhận dùng chung.
abstract final class AppFeedback {
  static void toast(
    BuildContext context,
    String message, {
    FeedbackType type = FeedbackType.info,
  }) {
    final (Color accent, IconData icon, String label) = switch (type) {
      FeedbackType.success => (
        EditorialColors.success,
        Icons.check_circle_outline,
        'THÀNH CÔNG',
      ),
      FeedbackType.warning => (
        EditorialColors.warning,
        Icons.warning_amber_outlined,
        'CẢNH BÁO',
      ),
      FeedbackType.error => (
        EditorialColors.danger,
        Icons.error_outline,
        'BÁO LỖI',
      ),
      FeedbackType.info => (
        EditorialColors.accent,
        Icons.info_outline,
        'THÔNG BÁO',
      ),
    };

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: EditorialColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
            side: BorderSide(color: accent, width: 1.5),
          ),
          content: Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message,
                      style: const TextStyle(
                        color: EditorialColors.text,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
  }

  /// Hộp thoại xác nhận hành động quan trọng (xóa, rời phòng thi, khóa tài khoản...).
  static Future<bool?> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Xác nhận',
    bool destructive = false,
  }) => showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: EditorialColors.danger)
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}
