import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/network_providers.dart';
import 'core/theme/editorial_theme.dart';
import 'features/auth/application/auth_controller.dart';
import 'router/app_router.dart';

/// Widget gốc của ứng dụng, cấu hình Riverpod `ProviderScope`, chủ đề Light Editorial,
/// ngôn ngữ `vi_VN`, đồng bộ trạng thái xác thực cho `GoRouter` và lắng nghe hết hạn phiên toàn app.
class ToeicLearningApp extends StatelessWidget {
  const ToeicLearningApp({super.key});

  @override
  Widget build(BuildContext context) => const ProviderScope(child: _AppRoot());
}

class _AppRoot extends ConsumerWidget {
  const _AppRoot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Đồng bộ trạng thái đăng nhập vào RouterAuthState để GoRouter thực hiện route guard.
    final auth = ref.watch(authControllerProvider);
    routerAuthState.update(
      isLoading: auth.isLoading,
      user: auth.valueOrNull,
    );

    // Lắng nghe tín hiệu 401 hoặc 403 (mã 2009 khóa tài khoản) từ DioClient ở tầng gốc
    // để đảm bảo kể cả các màn hình toàn màn hình (ExamTake, TestResult, Dictation...) đều tự chuyển về /login.
    ref.listen<bool?>(sessionExpiredProvider, (previous, expired) {
      if (expired != null) {
        ref.read(sessionExpiredProvider.notifier).state = null;
        appRouter.go(expired ? '/login?locked=true' : '/login');
      }
    });

    return MaterialApp.router(
      title: 'TOEIC Learning',
      debugShowCheckedModeBanner: false,
      locale: const Locale('vi', 'VN'),
      theme: EditorialTheme.light,
      routerConfig: appRouter,
    );
  }
}
