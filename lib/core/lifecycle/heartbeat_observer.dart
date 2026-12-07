import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/auth/data/auth_repository.dart';

class HeartbeatObserver extends StatefulWidget {
  const HeartbeatObserver({
    super.key,
    required this.repository,
    required this.authenticated,
    required this.child,
  });
  final AuthRepository repository;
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
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _sync(resumed: state == AppLifecycleState.resumed);
  void _sync({bool resumed = true}) {
    _timer?.cancel();
    if (widget.authenticated && resumed) {
      _timer = Timer.periodic(
        const Duration(seconds: 60),
        (_) => widget.repository.presence().catchError((_) {}),
      );
      widget.repository.presence().catchError((_) {});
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
