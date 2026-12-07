import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../auth/application/auth_controller.dart';

class TeacherApplicationScreen extends ConsumerStatefulWidget {
  const TeacherApplicationScreen({super.key});
  @override
  ConsumerState<TeacherApplicationScreen> createState() =>
      _TeacherApplicationScreenState();
}

class _TeacherApplicationScreenState
    extends ConsumerState<TeacherApplicationScreen> {
  final _statement = TextEditingController();
  Map<String, dynamic> _application = {};
  bool _loading = true, _submitting = false;
  Object? _error;

  String get _status =>
      (_application['status'] ?? _application['applicationStatus'] ?? 'NONE')
          .toString()
          .toUpperCase();
  String? _deepString(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is String && value.isNotEmpty) return value;
    for (final nested in map.values) {
      if (nested is Map) {
        final found = _deepString(Map<String, dynamic>.from(nested), key);
        if (found != null) return found;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _application = await ref
          .read(authRepositoryProvider)
          .myTeacherApplication();
      if (_statement.text.isEmpty) {
        _statement.text = (_application['statement'] ?? '').toString();
      }
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _submit() async {
    final user = ref.read(authControllerProvider).valueOrNull;
    if (user == null) {
      _notice('Đăng nhập để gửi hồ sơ giáo viên.');
      return;
    }
    if (user['role'] != 'ROLE_USER') {
      _notice('Tài khoản hiện tại không thể gửi hồ sơ mới.');
      return;
    }
    setState(() => _submitting = true);
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .submitTeacherApplication(_statement.text.trim());
      final checkoutUrl = _deepString(result, 'checkoutUrl');
      _application = result;
      if (mounted) setState(() {});
      if (checkoutUrl != null) await _openCheckout(checkoutUrl);
      await _load();
      if (checkoutUrl == null) {
        _notice('Đã gửi hồ sơ. Cập nhật trạng thái để kiểm tra thanh toán.');
      }
    } catch (e) {
      if (mounted) _notice('Không gửi được hồ sơ: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openCheckout(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
      _notice('Liên kết PayOS không hợp lệ.');
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      if (!opened && mounted) _notice('Không mở được trang PayOS.');
    } catch (e) {
      _notice('Không mở được trang thanh toán: $e');
    }
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  void dispose() {
    _statement.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Đăng ký Giáo viên'),
      actions: [
        IconButton(
          tooltip: 'Cập nhật trạng thái',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(
                    height: 440,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
              )
            : _error != null
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: 440,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Không tải được hồ sơ giáo viên.'),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _load,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: EditorialColors.secondary,
                      border: Border.all(color: EditorialColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TRỞ THÀNH GIÁO VIÊN',
                          style: TextStyle(
                            color: EditorialColors.accent,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Thanh toán phí đăng ký qua PayOS để gửi hồ sơ xét duyệt. Bạn sẽ trở thành giáo viên sau khi quản trị viên phê duyệt.',
                          style: TextStyle(height: 1.5),
                        ),
                        const SizedBox(height: 12),
                        _statusCard(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_canApply) ...[
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        side: const BorderSide(color: EditorialColors.line),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Giới thiệu ngắn (không bắt buộc)',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _statement,
                              minLines: 4,
                              maxLines: 8,
                              enabled: !_submitting,
                              decoration: const InputDecoration(
                                hintText: 'Chia sẻ kinh nghiệm giảng dạy hoặc mong muốn của bạn…',
                                border: OutlineInputBorder(),
                                alignLabelWithHint: true,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 50,
                              child: FilledButton.icon(
                                onPressed: _submitting ? null : _submit,
                                icon: Icon(
                                  _status == 'PENDING_PAYMENT'
                                      ? Icons.refresh
                                      : Icons.north_east,
                                ),
                                label: Text(
                                  _submitting
                                      ? 'Đang gửi…'
                                      : _status == 'PENDING_PAYMENT'
                                      ? 'Tạo lại QR / thanh toán'
                                      : 'Gửi hồ sơ và thanh toán',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (!_canApply) _processSteps(),
                  Image.asset(
                    'assets/images/teacher_application/teacher_application.png',
                    height: 210,
                    fit: BoxFit.contain,
                  ),
                ],
              ),
      ),
    ),
  );

  bool get _canApply => _status == 'NONE' || _status == 'PENDING_PAYMENT';

  Widget _statusCard() {
    final checkoutUrl = _deepString(_application, 'checkoutUrl');
    final color = switch (_status) {
      'APPROVED' => Colors.green,
      'REJECTED' => Colors.red,
      'PENDING_REVIEW' => Colors.orange,
      'PENDING_PAYMENT' => Colors.deepOrange,
      _ => EditorialColors.muted,
    };
    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.white,
      child: Row(
        children: [
          Icon(Icons.circle, size: 12, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _statusLabel(_status),
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
          if (_status == 'PENDING_PAYMENT' && checkoutUrl != null)
            IconButton(
              tooltip: 'Mở PayOS',
              onPressed: () => _openCheckout(checkoutUrl),
              icon: const Icon(Icons.open_in_browser),
            ),
        ],
      ),
    );
  }

  Widget _processSteps() => Card(
    elevation: 0,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: EditorialColors.line),
    ),
    child: const Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quy trình xét duyệt',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 12),
          Text('01  Gửi hồ sơ và thanh toán phí đăng ký'),
          SizedBox(height: 8),
          Text(
            '02  Hệ thống xác nhận thanh toán và chuyển hồ sơ đến quản trị viên',
          ),
          SizedBox(height: 8),
          Text('03  Sau khi được duyệt, bạn có thể bắt đầu giảng dạy'),
        ],
      ),
    ),
  );

  String _statusLabel(String status) => switch (status) {
    'PENDING_PAYMENT' => 'Chờ thanh toán phí đăng ký',
    'PENDING_REVIEW' => 'Đã thanh toán · Chờ xét duyệt',
    'APPROVED' => 'Hồ sơ đã được phê duyệt',
    'REJECTED' => 'Hồ sơ chưa được phê duyệt',
    _ => 'Chưa có hồ sơ đăng ký',
  };
}
