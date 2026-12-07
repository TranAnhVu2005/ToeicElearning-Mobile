import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/editorial_colors.dart';
import '../../features/auth/presentation/auth_screens.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/contact/presentation/contact_screen.dart';
import '../../features/courses/presentation/courses_screen.dart';
import '../../features/courses/presentation/course_detail_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/courses/presentation/exam_take_screen.dart';
import '../../features/courses/presentation/test_result_screen.dart';
import '../../features/courses/presentation/dictation_take_screen.dart';
import '../../features/ai/presentation/ai_assistant_sheet.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/notifications/application/notification_badge_controller.dart';
import '../../features/teachers/presentation/teacher_application_screen.dart';
import '../../features/payments/presentation/payment_result_screen.dart';
import '../lifecycle/heartbeat_observer.dart';
import '../../features/auth/application/auth_controller.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/login',
      builder: (context, state) => AiAssistantOverlay(
        child: LoginScreen(
          locked: state.uri.queryParameters['locked'] == 'true',
        ),
      ),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) =>
          const AiAssistantOverlay(child: RegisterScreen()),
    ),
    GoRoute(
      path: '/contact',
      builder: (context, state) =>
          const AiAssistantOverlay(child: ContactScreen()),
    ),
    GoRoute(
      path: '/exam/take/:testId',
      builder: (context, state) => ExamTakeScreen(
        testId: state.pathParameters['testId']!,
        part: int.tryParse(state.uri.queryParameters['part'] ?? ''),
        sourceResultId: state.uri.queryParameters['sourceResultId'],
      ),
    ),
    GoRoute(
      path: '/exam/results/:resultId',
      builder: (context, state) => TestResultScreen(
        resultId: state.pathParameters['resultId']!,
        testId: state.uri.queryParameters['testId'],
      ),
    ),
    GoRoute(
      path: '/payment/result',
      builder: (context, state) {
        final extra = state.extra;
        final values = extra is Map
            ? Map<String, dynamic>.from(extra)
            : <String, dynamic>{};
        return AiAssistantOverlay(
          child: PaymentResultScreen(
            transactionReference: state.uri.queryParameters['txnRef'] ?? '',
            checkoutUrl: values['checkoutUrl']?.toString(),
            testId: values['testId']?.toString(),
          ),
        );
      },
    ),
    ShellRoute(
      builder: (context, state, child) => _AppShell(child: child),
      routes: [
        for (final route in _tabs)
          GoRoute(
            path: route.path,
            pageBuilder: (context, state) => NoTransitionPage<void>(
              child: route.path == '/'
                  ? const HomeScreen()
                  : route.path == '/profile'
                  ? const ProfileScreen()
                  : route.path == '/courses'
                  ? const CoursesScreen()
                  : route.path == '/notifications'
                  ? const NotificationsScreen()
                  : route.path == '/teacher/application'
                  ? const TeacherApplicationScreen()
                  : _PlaceholderScreen(title: route.label),
            ),
          ),
        GoRoute(
          path: '/courses/:testId',
          builder: (context, state) =>
              CourseDetailScreen(testId: state.pathParameters['testId']!),
        ),
        GoRoute(
          path: '/courses/:testId/dictation',
          builder: (context, state) => DictationAuthGuard(
            child: DictationTakeScreen(
              testId: state.pathParameters['testId']!,
              partNumbers: state.uri.queryParameters['parts']
                  ?.split(',')
                  .map(int.tryParse)
                  .whereType<int>()
                  .toList(),
            ),
          ),
        ),
        GoRoute(
          path: '/teacher/application',
          builder: (context, state) => const TeacherApplicationScreen(),
        ),
      ],
    ),
  ],
);

class _Tab {
  const _Tab(this.path, this.label, this.icon);
  final String path;
  final String label;
  final IconData icon;
}

const _tabs = [
  _Tab('/', 'Trang chủ', Icons.home_outlined),
  _Tab('/courses', 'Đề thi', Icons.menu_book_outlined),
  _Tab('/classrooms', 'Lớp học', Icons.groups_outlined),
  _Tab('/notifications', 'Thông báo', Icons.notifications_none),
  _Tab('/profile', 'Cá nhân', Icons.person_outline),
];

class _AppShell extends ConsumerWidget {
  const _AppShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(sessionExpiredProvider, (previous, expired) {
      if (expired != null) {
        context.go(expired ? '/login?locked=true' : '/login');
        ref.read(sessionExpiredProvider.notifier).state = null;
      }
    });
    final path = GoRouterState.of(context).uri.path;
    final selected = path.startsWith('/courses/')
        ? 1
        : _tabs.indexWhere((tab) => tab.path == path).clamp(0, 4);
    final auth = ref.watch(authControllerProvider);
    final repo = ref.watch(authRepositoryProvider);
    final unreadCount = ref.watch(notificationBadgeProvider);
    return HeartbeatObserver(
      repository: repo,
      authenticated: auth.valueOrNull != null,
      child: Scaffold(
        body: Stack(
          children: [
            SafeArea(child: child),
            Positioned(
              right: 16,
              bottom: 16,
              child: FloatingActionButton(
                heroTag: 'nuna_global_fab',
                tooltip: 'Hỏi Trợ lý Nuna',
                onPressed: () => showAiAssistantSheet(context),
                child: const Icon(Icons.smart_toy_outlined),
              ),
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: selected,
          backgroundColor: EditorialColors.navBg,
          onDestinationSelected: (index) => context.go(_tabs[index].path),
          destinations: [
            for (final tab in _tabs)
              NavigationDestination(
                icon: tab.path == '/notifications'
                    ? Badge(
                        isLabelVisible: unreadCount > 0,
                        label: Text('$unreadCount'),
                        child: Icon(tab.icon),
                      )
                    : Icon(tab.icon),
                label: tab.label,
              ),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(
        children: [
          Image.asset(
            'assets/images/brand_logo.png',
            width: 38,
            height: 38,
            errorBuilder: (_, _, _) => const Icon(Icons.menu_book),
          ),
          const SizedBox(width: 10),
          Flexible(child: Text(title)),
        ],
      ),
    ),
    body: Center(child: Text(title)),
  );
}
