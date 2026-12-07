import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../auth/application/auth_controller.dart';
import '../application/notification_badge_controller.dart';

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
  bool _unreadOnly = false, _loading = true, _busy = false;
  bool _started = false;
  int _page = 1, _totalPages = 1, _unreadCount = 0;
  Object? _error;

  @override
  void initState() {
    super.initState();
  }

  Future<void> _loadCount() async {
    try {
      final count = await ref
          .read(authRepositoryProvider)
          .notificationUnreadCount();
      _unreadCount = (count['unreadCount'] as num?)?.toInt() ?? 0;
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
          .read(authRepositoryProvider)
          .notifications(
            unreadOnly: _unreadOnly,
            category: _category,
            page: requestedPage,
            size: 20,
          );
      final raw =
          response['content'] ?? response['items'] ?? response['notifications'];
      final items = raw is List
          ? raw.whereType<Map>().map(Map<String, dynamic>.from).toList()
          : <Map<String, dynamic>>[];
      _page = requestedPage;
      _totalPages =
          (response['totalPages'] as num?)?.toInt() ??
          (response['last'] == true
              ? requestedPage
              : requestedPage + (items.length == 20 ? 1 : 0));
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

  String _id(Map<String, dynamic> row) =>
      (row['notificationId'] ?? row['id'] ?? '').toString();
  bool _isRead(Map<String, dynamic> row) =>
      row['isRead'] == true || row['read'] == true;

  Future<void> _markRead(Map<String, dynamic> row) async {
    if (_isRead(row)) return;
    final id = _id(row);
    if (id.isEmpty) return;
    try {
      await ref.read(authRepositoryProvider).markNotificationRead(id);
      setState(() {
        row['isRead'] = true;
        _unreadCount = (_unreadCount - 1).clamp(0, 1 << 30);
      });
      ref.read(notificationBadgeProvider.notifier).setCount(_unreadCount);
      await ref.read(notificationBadgeProvider.notifier).refresh();
      if (_unreadOnly) await _load();
    } catch (e) {
      _notice('Không thể đánh dấu đã đọc: $e');
    }
  }

  Future<void> _markAllRead() async {
    setState(() => _busy = true);
    ref.read(notificationBadgeProvider.notifier).setCount(0);
    try {
      await ref.read(authRepositoryProvider).markAllNotificationsRead();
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
      _notice('Không thể đánh dấu đã đọc tất cả: $e');
      await _loadCount();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa thông báo'),
        content: const Text('Bạn có chắc muốn xóa thông báo này?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final wasUnread = !_isRead(row);
    try {
      await ref.read(authRepositoryProvider).deleteNotification(_id(row));
      setState(() {
        _rows.remove(row);
        if (wasUnread) _unreadCount = (_unreadCount - 1).clamp(0, 1 << 30);
      });
      ref.read(notificationBadgeProvider.notifier).setCount(_unreadCount);
      await ref.read(notificationBadgeProvider.notifier).refresh();
    } catch (e) {
      _notice('Không thể xóa thông báo: $e');
    }
  }

  Future<void> _deleteRead() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa thông báo đã đọc'),
        content: const Text('Toàn bộ thông báo đã đọc sẽ bị xóa. Tiếp tục?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).deleteReadNotifications();
      await _load();
    } catch (e) {
      _notice('Không thể xóa thông báo đã đọc: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    ref.listen(authControllerProvider, (previous, next) {
      if (next.valueOrNull != null && !_started) {
        _started = true;
        _load();
        _loadCount();
      }
    });
    if (auth.valueOrNull != null && !_started) {
      _started = true;
      _load();
      _loadCount();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Thông báo')),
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
                    FilledButton(
                      onPressed: () => context.go('/login'),
                      child: const Text('Đăng nhập'),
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
      SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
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
      SwitchListTile(
        title: const Text('Chỉ hiện chưa đọc'),
        value: _unreadOnly,
        onChanged: _setUnread,
        secondary: Badge(
          label: Text('$_unreadCount'),
          child: const Icon(Icons.mark_email_unread_outlined),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: FilledButton.tonalIcon(
                  onPressed: _busy || _unreadCount == 0 ? null : _markAllRead,
                  icon: const Icon(Icons.done_all),
                  label: const Text('Đọc tất cả'),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _deleteRead,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Xóa đã đọc'),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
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
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Không tải được thông báo.'),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => _load(),
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              : _rows.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 36),
                    Image.asset('assets/images/notifications/toby_sleeping.png', height: 130),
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
                  padding: const EdgeInsets.all(12),
                  itemCount: _rows.length + 1,
                  itemBuilder: (context, index) {
                    if (index == _rows.length) return _pagination();
                    final row = _rows[index];
                    return _notificationCard(row);
                  },
                ),
        ),
      ),
    ],
  );

  Widget _notificationCard(Map<String, dynamic> row) {
    final read = _isRead(row);
    final category = (row['category'] ?? 'SYSTEM').toString();
    final title = (row['title'] ?? row['notificationTitle'] ?? 'Thông báo')
        .toString();
    final body = (row['message'] ?? row['content'] ?? row['body'] ?? '')
        .toString();
    return Card(
      elevation: 0,
      color: read ? Colors.white : EditorialColors.accentSoft,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: EditorialColors.line),
        borderRadius: BorderRadius.circular(4),
      ),
      child: InkWell(
        onTap: () => _markRead(row),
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
                (row['createdAt'] ?? row['createdDate'] ?? '').toString(),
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
