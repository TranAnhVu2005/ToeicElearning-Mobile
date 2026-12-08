import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/editorial_brand_app_bar.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';
import '../application/notification_badge_controller.dart';
import '../data/notifications_repository.dart';

/// Màn hình Hộp thư Thông báo cá nhân:
/// - Lọc theo 6 danh mục (`ALL`, `EXAM`, `ASSIGNMENT`, `CLASSROOM`, `PAYMENT`, `SYSTEM`) và chưa đọc.
/// - Đánh dấu đã đọc (1 / tất cả), xóa thông báo (1 / tất cả đã đọc), định dạng giờ UTC+7
///   và điều hướng theo `targetUrl` khi bấm vào thông báo.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  static const _categories = <String, String>{
    'ALL': 'Tất cả',
    'EXAM': 'Kết quả thi',
    'ASSIGNMENT': 'Bài tập',
    'CLASSROOM': 'Lớp học',
    'PAYMENT': 'Thanh toán',
    'SYSTEM': 'Hệ thống',
  };

  List<Map<String, dynamic>> _rows = [];
  String _category = 'ALL';
  bool _unreadOnly = false;
  bool _loading = true;
  bool _busy = false;
  bool _started = false;
  int _page = 1;
  int _totalPages = 1;
  int _unreadCount = 0;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          ref.read(authControllerProvider).valueOrNull != null &&
          !_started) {
        _started = true;
        _load();
      }
    });
  }

  Future<void> _loadCount() async {
    try {
      _unreadCount = await ref
          .read(notificationsRepositoryProvider)
          .unreadCount();
      ref.read(notificationBadgeProvider.notifier).setCount(_unreadCount);
      if (mounted) setState(() {});
    } catch (_) {
      await ref.read(notificationBadgeProvider.notifier).refresh();
    }
  }

  Future<void> _load({int? page, bool append = false}) async {
    if (!append) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final requestedPage = page ?? 1;
      final response = await ref
          .read(notificationsRepositoryProvider)
          .list(
            unreadOnly: _unreadOnly,
            category: _category,
            page: requestedPage,
            size: 20,
          );
      final raw = response['content'];
      if (raw is! List || response['totalPages'] is! num) {
        throw const FormatException('Dữ liệu phân trang thông báo không hợp lệ.');
      }
      final items = raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
      _page = requestedPage;
      _totalPages = (response['totalPages'] as num).toInt();
      _rows = append ? [..._rows, ...items] : items;
      _error = null;
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
    await _loadCount();
  }

  Future<void> _setCategory(String value) async {
    setState(() {
      _category = value;
      _page = 1;
      _rows = [];
    });
    await _load();
  }

  Future<void> _setUnread(bool value) async {
    setState(() {
      _unreadOnly = value;
      _page = 1;
      _rows = [];
    });
    await _load();
  }

  String _id(Map<String, dynamic> row) => (row['id'] ?? '').toString();
  bool _isRead(Map<String, dynamic> row) => row['isRead'] == true;

  Future<void> _openNotification(Map<String, dynamic> row) async {
    await _markRead(row);
    final target = (row['targetUrl'] ?? '').toString().trim();
    if (!mounted || target.isEmpty) return;
    if (target.startsWith('/')) {
      context.push(target);
    }
  }

  Future<void> _markRead(Map<String, dynamic> row) async {
    if (_isRead(row)) return;
    final id = _id(row);
    if (id.isEmpty) return;
    try {
      await ref.read(notificationsRepositoryProvider).markRead(id);
      setState(() {
        row['isRead'] = true;
        _unreadCount = (_unreadCount - 1).clamp(0, 1 << 30);
      });
      ref.read(notificationBadgeProvider.notifier).setCount(_unreadCount);
      if (_unreadOnly) await _load();
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(
          context,
          parseApiError(e, fallback: 'Không thể đánh dấu đã đọc.'),
          type: FeedbackType.error,
        );
      }
    }
  }

  Future<void> _markAllRead() async {
    setState(() => _busy = true);
    ref.read(notificationBadgeProvider.notifier).setCount(0);
    try {
      await ref.read(notificationsRepositoryProvider).markAllRead();
      for (final row in _rows) {
        row['isRead'] = true;
      }
      _unreadCount = 0;
      if (_unreadOnly) {
        await _load();
      } else if (mounted) {
        setState(() {});
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(
          context,
          parseApiError(e, fallback: 'Không thể đánh dấu đã đọc tất cả.'),
          type: FeedbackType.error,
        );
      }
      await _loadCount();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'Xóa thông báo',
      message: 'Bạn có chắc muốn xóa thông báo này?',
      confirmLabel: 'Xóa',
      destructive: true,
    );
    if (confirmed != true) return;
    final wasUnread = !_isRead(row);
    try {
      await ref.read(notificationsRepositoryProvider).delete(_id(row));
      setState(() {
        _rows.remove(row);
        if (wasUnread) _unreadCount = (_unreadCount - 1).clamp(0, 1 << 30);
      });
      ref.read(notificationBadgeProvider.notifier).setCount(_unreadCount);
      await ref.read(notificationBadgeProvider.notifier).refresh();
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(
          context,
          parseApiError(e, fallback: 'Không thể xóa thông báo.'),
          type: FeedbackType.error,
        );
      }
    }
  }

  Future<void> _deleteRead() async {
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'Xóa thông báo đã đọc',
      message: 'Toàn bộ thông báo đã đọc sẽ bị xóa. Tiếp tục?',
      confirmLabel: 'Xóa',
      destructive: true,
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(notificationsRepositoryProvider).deleteRead();
      await _load();
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(
          context,
          parseApiError(e, fallback: 'Không thể xóa thông báo đã đọc.'),
          type: FeedbackType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.valueOrNull;
    final streak = user == null
        ? null
        : (user['currentStreak'] as num?)?.toInt() ?? 0;
    ref.listen(authControllerProvider, (previous, next) {
      if (next.valueOrNull != null && !_started) {
        _started = true;
        _load();
      }
    });

    return Scaffold(
      appBar: EditorialBrandAppBar(
        title: 'Thông báo',
        streakDays: streak,
        onStreakTap: () => context.go('/profile'),
        actions: [
          if (user != null)
            PopupMenuButton<String>(
              tooltip: 'Thao tác thông báo',
              enabled: !_busy,
              onSelected: (value) {
                if (value == 'read_all') _markAllRead();
                if (value == 'delete_read') _deleteRead();
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'read_all',
                  enabled: _unreadCount > 0,
                  child: const Row(
                    children: [
                      Icon(Icons.done_all, size: 18),
                      SizedBox(width: 8),
                      Text('Đánh dấu đọc tất cả'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete_read',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, size: 18),
                      SizedBox(width: 8),
                      Text('Xóa thông báo đã đọc'),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: auth.isLoading
            ? const Center(child: CircularProgressIndicator())
            : auth.valueOrNull == null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Đăng nhập để xem thông báo.'),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: () => context.go('/login'),
                        child: const Text('Đăng nhập'),
                      ),
                    ),
                  ],
                ),
              )
            : _notificationsBody(),
      ),
    );
  }

  Widget _notificationsBody() => Column(
    children: [
      _newspaperHeader(),
      const SizedBox(height: 8),
      SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text('Chưa đọc ($_unreadCount)'),
                selected: _unreadOnly,
                onSelected: _setUnread,
              ),
            ),
            for (final entry in _categories.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(entry.value),
                  selected: _category == entry.key,
                  onSelected: (_) => _setCategory(entry.key),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Expanded(
        child: RefreshIndicator(
          onRefresh: () => _load(),
          child: _loading
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(
                      height: 360,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                )
              : _error != null
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 360,
                      child: ErrorView(
                        message: parseApiError(
                          _error!,
                          fallback: 'Không tải được thông báo.',
                        ),
                        onRetry: () => _load(),
                      ),
                    ),
                  ],
                )
              : _rows.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 36),
                    Image.asset(
                      AppAssets.tobySleeping,
                      height: 130,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _unreadOnly
                          ? 'Bạn đã đọc hết thông báo.'
                          : 'Chưa có thông báo nào.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: EditorialColors.muted),
                    ),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
                  itemCount: _rows.length + 1,
                  itemBuilder: (context, index) {
                    if (index == _rows.length) return _pagination();
                    return _notificationCard(_rows[index]);
                  },
                ),
        ),
      ),
    ],
  );

  Widget _notificationCard(Map<String, dynamic> row) {
    final read = _isRead(row);
    final category = (row['category'] ?? 'SYSTEM').toString();
    final title = (row['title'] ?? 'Thông báo').toString();
    final body = (row['message'] ?? '').toString();

    return Card(
      elevation: 0,
      color: read ? Colors.white : EditorialColors.accentSoft,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: EditorialColors.line),
        borderRadius: BorderRadius.circular(4),
      ),
      child: InkWell(
        onTap: () => _openNotification(row),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontWeight: read ? FontWeight.w500 : FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    _categories[category] ?? category,
                    style: const TextStyle(
                      fontSize: 12,
                      color: EditorialColors.accent,
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Tùy chọn',
                    onSelected: (action) {
                      if (action == 'read') _markRead(row);
                      if (action == 'delete') _delete(row);
                    },
                    itemBuilder: (_) => [
                      if (!read)
                        const PopupMenuItem(
                          value: 'read',
                          child: Text('Đánh dấu đã đọc'),
                        ),
                      const PopupMenuItem(value: 'delete', child: Text('Xóa')),
                    ],
                  ),
                ],
              ),
              if (body.isNotEmpty)
                Text(body, maxLines: 4, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 6),
              Text(
                DateTimeUtils.formatDateTime(row['createdAt']),
                style: const TextStyle(
                  fontSize: 12,
                  color: EditorialColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Banner đầu trang Thông báo lấy cảm hứng từ mục báo giấy của web, tối ưu gọn cho mobile.
  Widget _newspaperHeader() {
    final total = _rows.length;
    final readCount = (total - _unreadCount).clamp(0, total);
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: EditorialColors.lineLight)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              AppAssets.notificationsNewspaper,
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
                    Colors.white.withValues(alpha: .76),
                    Colors.white.withValues(alpha: .96),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Theo dõi kết quả bài thi TOEIC, bài tập lớp và giao dịch VIP.',
                  style: TextStyle(fontSize: 13, color: EditorialColors.text),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _kpiChip('Hiển thị', '$total'),
                    const SizedBox(width: 8),
                    _kpiChip('Chưa đọc', '$_unreadCount', highlight: true),
                    const SizedBox(width: 8),
                    _kpiChip('Đã đọc', '$readCount'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiChip(String label, String value, {bool highlight = false}) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: highlight
                ? EditorialColors.accentSoft
                : Colors.white.withValues(alpha: .92),
            border: Border.all(
              color: highlight ? EditorialColors.accent : EditorialColors.line,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: EditorialColors.muted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: highlight
                      ? EditorialColors.accent
                      : EditorialColors.primary,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _pagination() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Trang trước',
          onPressed: _page <= 1 || _loading
              ? null
              : () => _load(page: _page - 1),
          icon: const Icon(Icons.chevron_left),
        ),
        Text('Trang $_page${_totalPages > 1 ? ' / $_totalPages' : ''}'),
        IconButton(
          tooltip: 'Trang sau',
          onPressed: _page >= _totalPages || _loading
              ? null
              : () => _load(page: _page + 1),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    ),
  );
}
