import 'dart:async';

import 'package:flutter/widgets.dart';

/// Widget quan sát vòng đời ứng dụng để gửi nhịp tim trực tuyến (`POST /api/user/presence`) mỗi 60 giây
/// khi người dùng đã đăng nhập và ứng dụng đang hiển thị ở tiền cảnh (`resumed`).
class HeartbeatObserver extends StatefulWidget {
  const HeartbeatObserver({
    super.key,
    required this.onHeartbeat,
    required this.authenticated,
    required this.child,
  });

  final Future<void> Function() onHeartbeat;
  final bool authenticated;
  final Widget child;

  @override
  State<HeartbeatObserver> createState() => _HeartbeatObserverState();
}

class _HeartbeatObserverState extends State<HeartbeatObserver>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  @override
  void didUpdateWidget(covariant HeartbeatObserver oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Chỉ đồng bộ lại timer khi trạng thái đăng nhập thực sự thay đổi, tránh gửi request thừa mỗi lần UI rebuild.
    if (oldWidget.authenticated != widget.authenticated) {
      _sync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _sync(resumed: state == AppLifecycleState.resumed);

  void _sync({bool resumed = true}) {
    _timer?.cancel();
    if (widget.authenticated && resumed) {
      _timer = Timer.periodic(
        const Duration(seconds: 60),
        (_) => widget.onHeartbeat().catchError((_) {}),
      );
      widget.onHeartbeat().catchError((_) {});
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
