import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../data/notifications_repository.dart';

final notificationBadgeProvider =
    StateNotifierProvider<NotificationBadgeController, int>((ref) {
      final controller = NotificationBadgeController(ref);
      ref.listen(authControllerProvider, (previous, next) {
        if (next.valueOrNull != null) {
          controller.refresh();
        } else if (next.hasValue) {
          controller.setCount(0);
        }
      });
      return controller;
    });

/// Controller đồng bộ số lượng thông báo chưa đọc trên thanh điều hướng dưới cùng.
class NotificationBadgeController extends StateNotifier<int> {
  NotificationBadgeController(this._ref) : super(0) {
    if (_ref.read(authControllerProvider).valueOrNull != null) refresh();
  }

  final Ref _ref;

  Future<void> refresh() async {
    if (_ref.read(authControllerProvider).valueOrNull == null) return;
    try {
      state = await _ref.read(notificationsRepositoryProvider).unreadCount();
    } catch (_) {
      // Keep the last known badge when the count endpoint is temporarily unavailable.
    }
  }

  void setCount(int value) => state = value < 0 ? 0 : value;
}
