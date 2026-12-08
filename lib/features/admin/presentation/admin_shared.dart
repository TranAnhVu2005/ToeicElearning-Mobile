import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/role_utils.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/editorial_brand_app_bar.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';

/// Trích xuất danh sách bản ghi từ phản hồi phân trang cho các màn hình quản trị.
List<Map<String, dynamic>> adminList(dynamic value) => ApiClient.listData(value);

String adminId(Map<String, dynamic> value) =>
    '${value['id'] ?? value['userId'] ?? value['paymentId'] ?? value['applicationId'] ?? value['testId'] ?? ''}';

/// Lớp nền dùng chung cho 5 màn hình Quản trị (`Dashboard`, `Users`, `Tests`, `Payments`, `TeacherApplications`):
/// - Tự động kiểm tra quyền `ROLE_ADMIN`.
/// - Quản lý phân trang chuẩn theo `ApiPage` (`isLast`, `totalPages`).
/// - Cung cấp thanh điều hướng giữa các tab quản trị và `runAction` xử lý lỗi chuẩn hóa.
abstract class AdminScreenState<T extends ConsumerStatefulWidget>
    extends ConsumerState<T> {
  bool loading = true;
  Object? error;
  List<Map<String, dynamic>> rows = [];
  Map<String, dynamic> summary = {};
  int page = 1;
  int totalPages = 1;
  bool isLastPage = true;
  String filter = 'ALL';
  String keyword = '';

  String get title;
  Future<void> load();

  bool get isAdmin =>
      RoleUtils.isAdmin(ref.read(authControllerProvider).valueOrNull);

  Future<void> loadSafely(Future<void> Function() action) async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    if (!RoleUtils.isAdmin(ref.read(authControllerProvider).valueOrNull)) {
      if (mounted) setState(() => loading = false);
      return;
    }
    try {
      await action();
    } catch (exception) {
      error = exception;
    }
    if (mounted) setState(() => loading = false);
  }

  /// Cập nhật `rows` và metadata phân trang từ `ApiPage`.
  void applyPage(dynamic response) {
    final parsed = ApiClient.pageData(response);
    rows = parsed.content;
    page = parsed.pageNumber;
    totalPages = parsed.totalPages;
    isLastPage = parsed.isLast;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final admin = RoleUtils.isAdmin(user);
    final streak = user == null
        ? null
        : (user['currentStreak'] as num?)?.toInt() ?? 0;

    return Scaffold(
      appBar: EditorialBrandAppBar(
        title: title,
        streakDays: streak,
        onStreakTap: () => context.go('/profile'),
        actions: [
          IconButton(
            onPressed: load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Làm mới',
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
            children: [
              _adminHeaderBanner(context),
              const SizedBox(height: 12),
              if (!admin)
                SizedBox(
                  height: 220,
                  child: ErrorView(
                    message: 'Chức năng này chỉ dành cho Quản trị viên.',
                    onRetry: () => context.go('/'),
                  ),
                )
              else if (loading)
                const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (error != null)
                SizedBox(
                  height: 220,
                  child: ErrorView(
                    message: parseApiError(
                      error!,
                      fallback: 'Không tải được dữ liệu quản trị.',
                    ),
                    onRetry: load,
                  ),
                )
              else ...[
                ...buildContent(context),
                if (rows.isEmpty && summary.isEmpty)
                  const SizedBox(
                    height: 220,
                    child: EmptyView(message: 'Chưa có dữ liệu.'),
                  ),
                if (rows.isNotEmpty) pagination(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> buildContent(BuildContext context);

  Widget pagination() => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: page <= 1 || loading
                ? null
                : () {
                    page--;
                    load();
                  },
            child: const Text('Trang trước'),
          ),
        ),
        Text('Trang $page / $totalPages'),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: isLastPage || loading
                ? null
                : () {
                    page++;
                    load();
                  },
            child: const Text('Trang sau'),
          ),
        ),
      ],
    ),
  );

  /// Banner đầu trang Quản trị lấy cảm hứng từ `AdminPageHeader` trên web (ảnh thư viện + gradient sáng).
  Widget _adminHeaderBanner(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: EditorialColors.lineLight),
      borderRadius: BorderRadius.circular(4),
    ),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            AppAssets.coursesLibrary,
            fit: BoxFit.cover,
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: .72),
                  Colors.white.withValues(alpha: .97),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: EditorialColors.primary,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Theo dõi hệ thống, người dùng, đề thi, giao dịch PayOS và hồ sơ giáo viên.',
                style: TextStyle(fontSize: 12, color: EditorialColors.muted),
              ),
              const SizedBox(height: 10),
              adminNavigation(context),
            ],
          ),
        ),
      ],
    ),
  );

  Widget adminNavigation(BuildContext context) {
    final currentPath = GoRouterState.of(context).uri.path;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in const [
              ('Tổng quan', '/admin/dashboard'),
              ('Người dùng', '/admin/users'),
              ('Đề thi', '/admin/tests'),
              ('Thanh toán', '/admin/payments'),
              ('Hồ sơ giáo viên', '/admin/teacher-applications'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: currentPath == item.$2
                    ? FilledButton(
                        onPressed: () => context.go(item.$2),
                        child: Text(item.$1),
                      )
                    : OutlinedButton(
                        onPressed: () => context.go(item.$2),
                        child: Text(item.$1),
                      ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> runAction(
    Future<dynamic> Function() action, {
    String success = 'Đã cập nhật.',
  }) async {
    try {
      await action();
      if (mounted) {
        AppFeedback.toast(context, success, type: FeedbackType.success);
      }
      await load();
    } catch (exception) {
      if (mounted) {
        AppFeedback.toast(
          context,
          parseApiError(exception),
          type: FeedbackType.error,
        );
      }
    }
  }
}
