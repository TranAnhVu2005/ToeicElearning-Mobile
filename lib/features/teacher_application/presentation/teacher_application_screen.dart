import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/role_utils.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../auth/application/auth_controller.dart';
import '../data/teacher_application_repository.dart';

/// Màn hình Đăng ký Giáo viên:
/// - Gửi hồ sơ, thanh toán phí xét duyệt qua PayOS hoặc tạo lại mã QR nếu link cũ hết hạn.
/// - Hiển thị trạng thái hồ sơ (`PENDING_PAYMENT`, `PENDING_REVIEW`, `APPROVED`, `REJECTED` kèm lý do từ chối)
///   và tự động đồng bộ trạng thái khi quay lại từ trình duyệt PayOS.
class TeacherApplicationScreen extends ConsumerStatefulWidget {
  const TeacherApplicationScreen({super.key});

  @override
  ConsumerState<TeacherApplicationScreen> createState() =>
      _TeacherApplicationScreenState();
}

class _TeacherApplicationScreenState
    extends ConsumerState<TeacherApplicationScreen>
    with WidgetsBindingObserver {
  final _statement = TextEditingController();
  Map<String, dynamic> _application = {};
  bool _loading = true;
  bool _submitting = false;
  bool _openedCheckout = false;
  Object? _error;

  String get _status =>
      (_application['status'] ?? 'NONE').toString().toUpperCase();

  bool get _canApply =>
      _status == 'NONE' ||
      _status == 'PENDING_PAYMENT' ||
      _status == 'REJECTED';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _statement.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _openedCheckout && !_loading) {
      _openedCheckout = false;
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _application = await ref
          .read(teacherApplicationRepositoryProvider)
          .mine();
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
      AppFeedback.toast(
        context,
        'Đăng nhập để gửi hồ sơ giáo viên.',
        type: FeedbackType.warning,
      );
      return;
    }
    if (RoleUtils.extractRole(user) != 'ROLE_USER') {
      AppFeedback.toast(
        context,
        'Tài khoản hiện tại không thể gửi hồ sơ mới.',
        type: FeedbackType.warning,
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final result = await ref
          .read(teacherApplicationRepositoryProvider)
          .submit(_statement.text.trim());
      _application = result;
      final checkoutUrl = (result['checkoutUrl'] ?? '').toString().trim();
      if (mounted) setState(() {});
      if (checkoutUrl.isNotEmpty) {
        _openedCheckout = true;
        await _openCheckout(checkoutUrl);
      } else if (mounted) {
        AppFeedback.toast(
          context,
          'Đã gửi hồ sơ. Vui lòng kiểm tra trạng thái thanh toán.',
          type: FeedbackType.success,
        );
        await _load();
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(
          context,
          parseApiError(e, fallback: 'Không gửi được hồ sơ.'),
          type: FeedbackType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openCheckout(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Liên kết PayOS không hợp lệ.',
          type: FeedbackType.warning,
        );
      }
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      if (!opened && mounted) {
        AppFeedback.toast(
          context,
          'Không mở được trang PayOS.',
          type: FeedbackType.warning,
        );
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.toast(
          context,
          parseApiError(e, fallback: 'Không mở được trang thanh toán.'),
          type: FeedbackType.error,
        );
      }
    }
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
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              parseApiError(
                                _error!,
                                fallback: 'Không tải được hồ sơ giáo viên.',
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                onPressed: _load,
                                child: const Text('Thử lại'),
                              ),
                            ),
                          ],
                        ),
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
                      borderRadius: BorderRadius.circular(3),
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
                  if (_canApply)
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(3),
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
                                hintText:
                                    'Chia sẻ kinh nghiệm giảng dạy hoặc mong muốn của bạn…',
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
                                      : _status == 'REJECTED'
                                      ? 'Nộp lại hồ sơ và thanh toán'
                                      : 'Gửi hồ sơ và thanh toán',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (!_canApply) _processSteps(),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Stack(
                      children: [
                        Image.asset(
                          AppAssets.teacherBg,
                          height: 210,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.white.withValues(alpha: .15),
                                  Colors.white.withValues(alpha: .55),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    ),
  );

  Widget _statusCard() {
    final checkoutUrl = (_application['checkoutUrl'] ?? '').toString().trim();
    final rejectionReason = (_application['rejectionReason'] ?? '')
        .toString()
        .trim();
    final color = switch (_status) {
      'APPROVED' => EditorialColors.success,
      'REJECTED' => EditorialColors.danger,
      'PENDING_REVIEW' => EditorialColors.warning,
      'PENDING_PAYMENT' => Colors.deepOrange,
      _ => EditorialColors.muted,
    };

    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.circle, size: 12, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _statusLabel(_status),
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
              ),
              if (_status == 'PENDING_PAYMENT' && checkoutUrl.isNotEmpty)
                IconButton(
                  tooltip: 'Mở PayOS',
                  onPressed: () {
                    _openedCheckout = true;
                    _openCheckout(checkoutUrl);
                  },
                  icon: const Icon(Icons.open_in_browser),
                ),
            ],
          ),
          if (_status == 'REJECTED' && rejectionReason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Lý do từ chối: $rejectionReason',
              style: const TextStyle(color: EditorialColors.danger),
            ),
          ],
          if (_application['reviewedAt'] != null) ...[
            const SizedBox(height: 4),
            Text(
              'Xét duyệt lúc: ${DateTimeUtils.formatDateTime(_application['reviewedAt'])}',
              style: const TextStyle(
                fontSize: 12,
                color: EditorialColors.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _processSteps() => Card(
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(3),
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
          Text('03  Sau khi được duyệt, bạn có thể bắt đầu tạo lớp và giảng dạy'),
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
