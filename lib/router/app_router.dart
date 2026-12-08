import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/lifecycle/heartbeat_observer.dart';
import '../core/theme/editorial_colors.dart';
import '../core/utils/role_utils.dart';
import '../features/admin/presentation/admin_screens.dart';
import '../features/ai/presentation/ai_assistant_sheet.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/auth_screens.dart';
import '../features/classrooms/presentation/classrooms_screen.dart';
import '../features/contact/presentation/contact_screen.dart';
import '../features/courses/presentation/course_detail_screen.dart';
import '../features/courses/presentation/courses_screen.dart';
import '../features/dictation/presentation/dictation_take_screen.dart';
import '../features/exam/presentation/exam_take_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/notifications/application/notification_badge_controller.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/payments/presentation/payment_result_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/results/presentation/test_result_screen.dart';
import '../features/teacher_application/presentation/teacher_application_screen.dart';
import '../features/test_builder/presentation/test_builder_screen.dart';

/// Trạng thái xác thực nhẹ dùng làm `refreshListenable` cho `GoRouter`
/// để tự động kiểm tra lại quyền truy cập route khi người dùng đăng nhập hoặc đăng xuất.
class RouterAuthState extends ChangeNotifier {
  bool _isLoading = true;
  Map<String, dynamic>? _user;

  bool get isLoading => _isLoading;
  Map<String, dynamic>? get user => _user;

  void update({required bool isLoading, required Map<String, dynamic>? user}) {
    final changed = _isLoading != isLoading || !identical(_user, user);
    _isLoading = isLoading;
    _user = user;
    if (changed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }
}

final routerAuthState = RouterAuthState();

bool _requiresAuth(String path) {
  if (path == '/profile' ||
      path == '/classrooms' ||
      path.startsWith('/classrooms/') ||
      path == '/notifications' ||
      path == '/teacher/application' ||
      path == '/payment/result' ||
      path.startsWith('/admin') ||
      path.startsWith('/results/') ||
      path.startsWith('/exam/')) {
    return true;
  }
  if (path.startsWith('/courses/') &&
      (path.endsWith('/take') || path.endsWith('/dictation'))) {
    return true;
  }
  return false;
}

List<int>? _parsePartNumbers(GoRouterState state) {
  final raw =
      state.uri.queryParameters['parts'] ?? state.uri.queryParameters['part'];
  if (raw == null || raw.trim().isEmpty) return null;
  final parsed = raw
      .split(',')
      .map((item) => int.tryParse(item.trim()))
      .whereType<int>()
      .where((part) => part >= 1 && part <= 7)
      .toList();
  return parsed.isEmpty ? null : parsed;
}

bool? _parseIsVip(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  if (raw.toLowerCase() == 'true') return true;
  if (raw.toLowerCase() == 'false') return false;
  return null;
}

/// Bộ định tuyến trung tâm của ứng dụng (`GoRouter`), tách biệt các màn hình toàn màn hình
/// (phòng thi, kết quả, nghe chép chính tả, trình soạn đề, thanh toán) khỏi `ShellRoute` có BottomNav và Nuna FAB.
final appRouter = GoRouter(
  initialLocation: '/courses',
  refreshListenable: routerAuthState,
  redirect: (context, state) {
    final path = state.uri.path;
    final user = routerAuthState.user;
    if (path == '/' || path == '/practice') {
      return RoleUtils.isAdmin(user) ? '/admin/dashboard' : '/courses';
    }
    if (routerAuthState.isLoading) {
      return null;
    }
    if (_requiresAuth(path) && user == null) {
      final from = Uri.encodeComponent(state.uri.toString());
      return '/login?from=$from';
    }
    if (path.startsWith('/admin') && !RoleUtils.isAdmin(user)) {
      return '/courses';
    }
    if (path == '/teacher/application') {
      if (RoleUtils.isAdmin(user)) return '/admin/teacher-applications';
      if (RoleUtils.isTeacher(user)) return '/classrooms';
    }
    if (RegExp(r'^/classrooms/[^/]+/tests').hasMatch(path)) {
      if (RoleUtils.isAdmin(user)) return '/admin/tests';
      if (!RoleUtils.isTeacher(user)) return '/classrooms';
    }
    if ((path == '/classrooms' || path.startsWith('/classrooms/')) &&
        RoleUtils.isAdmin(user)) {
      return '/admin/dashboard';
    }
    return null;
  },
  errorBuilder: (context, state) => Scaffold(
    appBar: AppBar(title: const Text('Không tìm thấy trang')),
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.search_off_outlined,
                size: 56,
                color: EditorialColors.muted,
              ),
              const SizedBox(height: 12),
              Text(
                'Đường dẫn không tồn tại',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Trang bạn đang tìm không có trong ứng dụng hoặc đã thay đổi.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => context.go('/'),
                child: const Text('Về trang chủ'),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
  routes: [
    GoRoute(
      path: '/login',
      builder: (context, state) => AiAssistantOverlay(
        pageContext: state.uri.path,
        child: LoginScreen(
          locked: state.uri.queryParameters['locked'] == 'true',
          fromLocation: state.uri.queryParameters['from'],
        ),
      ),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => AiAssistantOverlay(
        pageContext: state.uri.path,
        child: const RegisterScreen(),
      ),
    ),
    GoRoute(
      path: '/contact',
      builder: (context, state) => AiAssistantOverlay(
        pageContext: state.uri.path,
        child: const ContactScreen(),
      ),
    ),
    // Màn hình phòng thi: luôn nằm ngoài ShellRoute để ẩn BottomNav và Trợ lý AI Nuna.
    GoRoute(
      path: '/courses/:testId/take',
      builder: (context, state) => ExamTakeScreen(
        testId: state.pathParameters['testId']!,
        mode: state.uri.queryParameters['mode'],
        partNumbers: _parsePartNumbers(state),
        durationMinutes: int.tryParse(
          state.uri.queryParameters['duration'] ??
              state.uri.queryParameters['time'] ??
              '',
        ),
        sourceResultId: state.uri.queryParameters['sourceResultId'],
        assignmentId: state.uri.queryParameters['assignmentId'],
        questionIds: (state.uri.queryParameters['questionIds'] ?? '')
            .split(',')
            .where((id) => id.isNotEmpty)
            .toList(),
      ),
    ),
    // Alias giữ tương thích cho các liên kết cũ `/exam/take/:testId`.
    GoRoute(
      path: '/exam/take/:testId',
      builder: (context, state) => ExamTakeScreen(
        testId: state.pathParameters['testId']!,
        mode: state.uri.queryParameters['mode'],
        partNumbers: _parsePartNumbers(state),
        durationMinutes: int.tryParse(
          state.uri.queryParameters['duration'] ??
              state.uri.queryParameters['time'] ??
              '',
        ),
        sourceResultId: state.uri.queryParameters['sourceResultId'],
        assignmentId: state.uri.queryParameters['assignmentId'],
        questionIds: (state.uri.queryParameters['questionIds'] ?? '')
            .split(',')
            .where((id) => id.isNotEmpty)
            .toList(),
      ),
    ),
    // Màn hình nghe chép chính tả: nằm ngoài ShellRoute để tập trung hoàn toàn vào audio và nhập liệu.
    GoRoute(
      path: '/courses/:testId/dictation',
      builder: (context, state) => DictationAuthGuard(
        child: DictationTakeScreen(
          testId: state.pathParameters['testId']!,
          partNumbers: _parsePartNumbers(state),
          initialSpeed: double.tryParse(
            state.uri.queryParameters['speed'] ?? '',
          ),
        ),
      ),
    ),
    // Màn hình kết quả & xem lại chi tiết bài thi (gắn Nuna theo ngữ cảnh resultId).
    GoRoute(
      path: '/results/:resultId',
      builder: (context, state) => TestResultScreen(
        resultId: state.pathParameters['resultId']!,
        testId: state.uri.queryParameters['testId'],
        assignmentView: state.uri.queryParameters['assignmentView'] == 'true',
      ),
    ),
    // Alias giữ tương thích cho `/exam/results/:resultId`.
    GoRoute(
      path: '/exam/results/:resultId',
      builder: (context, state) => TestResultScreen(
        resultId: state.pathParameters['resultId']!,
        testId: state.uri.queryParameters['testId'],
        assignmentView: state.uri.queryParameters['assignmentView'] == 'true',
      ),
    ),
    // Trình soạn đề Admin & Lớp học: chạy toàn màn hình để đủ không gian nhập câu hỏi và tránh thoát nhầm.
    GoRoute(
      path: '/admin/tests/new',
      builder: (context, state) => const TestBuilderScreen(),
    ),
    GoRoute(
      path: '/admin/tests/:testId/edit',
      builder: (context, state) =>
          TestBuilderScreen(testId: state.pathParameters['testId']),
    ),
    GoRoute(
      path: '/classrooms/:classroomId/tests/new',
      builder: (context, state) =>
          TestBuilderScreen(classroomId: state.pathParameters['classroomId']),
    ),
    GoRoute(
      path: '/classrooms/:classroomId/tests/:testId/edit',
      builder: (context, state) => TestBuilderScreen(
        classroomId: state.pathParameters['classroomId'],
        testId: state.pathParameters['testId'],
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
          pageContext: state.uri.path,
          child: PaymentResultScreen(
            transactionReference:
                state.uri.queryParameters['txnRef'] ??
                state.uri.queryParameters['orderCode'] ??
                '',
            checkoutUrl: values['checkoutUrl']?.toString(),
            testId: values['testId']?.toString(),
          ),
        );
      },
    ),
    ShellRoute(
      builder: (context, state, child) =>
          _AppShell(currentPath: state.uri.path, child: child),
      routes: [
        for (final route in _tabs)
          GoRoute(
            path: route.path,
            pageBuilder: (context, state) =>
                NoTransitionPage<void>(child: _buildTabScreen(route, state)),
          ),
        GoRoute(
          path: '/intro',
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(
          path: '/classrooms/:classroomId',
          builder: (context, state) => ClassroomDetailScreen(
            classroomId: state.pathParameters['classroomId']!,
            classroom: state.extra is Map
                ? Map<String, dynamic>.from(state.extra as Map)
                : null,
          ),
        ),
        GoRoute(
          path: '/admin/dashboard',
          builder: (context, state) => const AdminDashboardScreen(),
        ),
        GoRoute(
          path: '/admin/users',
          builder: (context, state) => const AdminUsersScreen(),
        ),
        GoRoute(
          path: '/admin/payments',
          builder: (context, state) => const AdminPaymentsScreen(),
        ),
        GoRoute(
          path: '/admin/teacher-applications',
          builder: (context, state) => const AdminTeacherApplicationsScreen(),
        ),
        GoRoute(
          path: '/admin/tests',
          builder: (context, state) => const AdminTestsScreen(),
        ),
        GoRoute(
          path: '/classrooms/:classroomId/tests',
          builder: (context, state) => ClassroomTestsScreen(
            classroomId: state.pathParameters['classroomId']!,
          ),
        ),
        GoRoute(
          path: '/courses/:testId',
          builder: (context, state) =>
              CourseDetailScreen(testId: state.pathParameters['testId']!),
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
  const _Tab(this.path, this.label, this.icon, this.selectedIcon);
  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

Widget _buildTabScreen(_Tab route, GoRouterState state) => switch (route.path) {
  '/profile' => ProfileScreen(initialTab: state.uri.queryParameters['tab']),
  '/courses' => CoursesScreen(
    initialCategory: state.uri.queryParameters['category'],
    initialIsVip: _parseIsVip(state.uri.queryParameters['isVip']),
  ),
  '/notifications' => const NotificationsScreen(),
  '/classrooms' => ClassroomsScreen(
    joinCode: state.uri.queryParameters['joinCode'],
  ),
  _ => throw StateError('Chưa đăng ký màn hình cho tab ${route.path}.'),
};

const _tabs = [
  _Tab('/courses', 'Đề thi', Icons.menu_book_outlined, Icons.menu_book),
  _Tab('/classrooms', 'Lớp học', Icons.groups_outlined, Icons.groups),
  _Tab(
    '/notifications',
    'Thông báo',
    Icons.notifications_outlined,
    Icons.notifications,
  ),
  _Tab('/profile', 'Cá nhân', Icons.person_outline, Icons.person),
];

List<_Tab> _tabsForUser(Map<String, dynamic>? user) {
  final isAdmin = RoleUtils.isAdmin(user);
  return [
    const _Tab(
      '/courses',
      'Đề thi',
      Icons.menu_book_outlined,
      Icons.menu_book,
    ),
    isAdmin
        ? const _Tab(
            '/admin/dashboard',
            'Quản trị',
            Icons.admin_panel_settings_outlined,
            Icons.admin_panel_settings,
          )
        : const _Tab(
            '/classrooms',
            'Lớp học',
            Icons.groups_outlined,
            Icons.groups,
          ),
    const _Tab(
      '/notifications',
      'Thông báo',
      Icons.notifications_outlined,
      Icons.notifications,
    ),
    const _Tab('/profile', 'Cá nhân', Icons.person_outline, Icons.person),
  ];
}

/// Khung điều hướng chính 4 tab chuẩn mobile (tự động đổi tab Lớp học thành Quản trị cho `ROLE_ADMIN`)
/// kèm nút mở Trợ lý AI Nuna và Heartbeat 60s.
class _AppShell extends ConsumerWidget {
  const _AppShell({required this.currentPath, required this.child});
  final String currentPath;
  final Widget child;

  int _resolveSelectedIndex(String path, bool isAdmin) {
    if (isAdmin && path.startsWith('/admin')) return 1;
    if (!isAdmin && path.startsWith('/classrooms')) return 1;
    if (path.startsWith('/notifications')) return 2;
    if (path.startsWith('/profile') ||
        path.startsWith('/teacher') ||
        path.startsWith('/admin')) {
      return 3;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.valueOrNull;
    final isAdmin = RoleUtils.isAdmin(user);
    final tabs = _tabsForUser(user);
    final selected = _resolveSelectedIndex(currentPath, isAdmin);
    final repo = ref.watch(authRepositoryProvider);
    final unreadCount = ref.watch(notificationBadgeProvider);

    return HeartbeatObserver(
      onHeartbeat: repo.presence,
      authenticated: user != null,
      child: Scaffold(
        body: Stack(
          children: [
            SafeArea(child: child),
            Positioned(
              right: 16,
              bottom: 16,
              child: NunaFloatingButton(
                tooltip: 'Hỏi Trợ lý Nuna',
                onPressed: () =>
                    showAiAssistantSheet(context, pageContext: currentPath),
              ),
            ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: EditorialColors.lineLight)),
          ),
          child: NavigationBar(
            height: 68,
            selectedIndex: selected,
            backgroundColor: EditorialColors.navBg,
            indicatorColor: EditorialColors.accentSoft,
            onDestinationSelected: (index) => context.go(tabs[index].path),
            destinations: [
              for (final tab in tabs)
                NavigationDestination(
                  icon: tab.path == '/notifications'
                      ? Badge(
                          isLabelVisible: unreadCount > 0,
                          label: Text('$unreadCount'),
                          child: Icon(tab.icon),
                        )
                      : Icon(tab.icon),
                  selectedIcon: tab.path == '/notifications'
                      ? Badge(
                          isLabelVisible: unreadCount > 0,
                          label: Text('$unreadCount'),
                          child: Icon(
                            tab.selectedIcon,
                            color: EditorialColors.accent,
                          ),
                        )
                      : Icon(tab.selectedIcon, color: EditorialColors.accent),
                  label: tab.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
