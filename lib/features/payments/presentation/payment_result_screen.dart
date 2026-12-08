import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../../core/theme/editorial_typography.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/widgets/app_feedback.dart';
import '../data/payments_repository.dart';

/// Màn hình Kết quả thanh toán PayOS:
/// - Tự động đồng bộ trạng thái thật từ máy chủ (`/api/payments/me/{txnRef}`), không tin query redirect.
/// - Tự động đồng bộ lại khi người dùng quay về ứng dụng từ trình duyệt PayOS (`AppLifecycleState.resumed`).
class PaymentResultScreen extends ConsumerStatefulWidget {
  const PaymentResultScreen({
    super.key,
    required this.transactionReference,
    this.checkoutUrl,
    this.testId,
  });

  final String transactionReference;
  final String? checkoutUrl;
  final String? testId;

  @override
  ConsumerState<PaymentResultScreen> createState() =>
      _PaymentResultScreenState();
}

class _PaymentResultScreenState extends ConsumerState<PaymentResultScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _payment;
  Object? _error;
  bool _loading = true;
  bool _openedCheckout = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Khi người dùng hoàn tất hoặc hủy ở trình duyệt PayOS và quay lại app, đồng bộ lại trạng thái đơn.
    if (state == AppLifecycleState.resumed && _openedCheckout && !_loading) {
      _refreshStatus();
    }
  }

  Future<void> _refreshStatus() async {
    if (widget.transactionReference.trim().isEmpty) {
      setState(() {
        _error = const FormatException('Thiếu mã giao dịch.');
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Nguồn xác nhận duy nhất là endpoint máy chủ, không dựa vào query string trình duyệt.
      _payment = await ref
          .read(paymentsRepositoryProvider)
          .status(widget.transactionReference);
      _error = null;
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
    if (mounted && !_openedCheckout && widget.checkoutUrl != null) {
      _openedCheckout = true;
      await _openCheckout();
    }
  }

  Future<void> _openCheckout() async {
    final raw = widget.checkoutUrl;
    if (raw == null || raw.isEmpty) return;
    final uri = Uri.tryParse(raw);
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
      if (mounted) {
        AppFeedback.toast(
          context,
          'Liên kết thanh toán không hợp lệ.',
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
          'Không mở được trang thanh toán PayOS.',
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

  String get _status => (_payment?['status'] ?? 'PENDING').toString().toUpperCase();
  bool get _pending => _status == 'PENDING';
  bool get _success => _status == 'SUCCESS';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Kết quả thanh toán'),
      leading: IconButton(
        tooltip: 'Quay lại',
        onPressed: () => context.go(
          widget.testId == null
              ? '/profile?tab=payments'
              : '/courses/${widget.testId}',
        ),
        icon: const Icon(Icons.arrow_back),
      ),
    ),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _refreshStatus,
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
                                fallback:
                                    'Chưa thể đồng bộ trạng thái giao dịch.',
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                onPressed: _refreshStatus,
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
                padding: const EdgeInsets.all(20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: _success
                          ? const Color(0xFFEAF7EF)
                          : _pending
                          ? const Color(0xFFFFFBEB)
                          : const Color(0xFFFFEEEE),
                      border: Border.all(color: EditorialColors.line),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          _success
                              ? Icons.check_circle_outline
                              : _pending
                              ? Icons.hourglass_top
                              : Icons.error_outline,
                          size: 56,
                          color: _success
                              ? EditorialColors.success
                              : _pending
                              ? EditorialColors.warning
                              : EditorialColors.danger,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _statusLabel(_status),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          (_payment?['productNameSnapshot'] ??
                                  _payment?['productName'] ??
                                  'Giao dịch PayOS')
                              .toString(),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          DateTimeUtils.formatVnd(
                            _payment?['amount'] ?? _payment?['amountVnd'],
                            fallback: '—',
                          ),
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            color: EditorialColors.accent,
                            fontFeatures: EditorialTypography.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _detail(
                    'Mã giao dịch',
                    widget.transactionReference,
                    mono: true,
                  ),
                  _detail(
                    'Mã đơn PayOS',
                    _payment?['payosOrderCode']?.toString() ?? '—',
                    mono: true,
                  ),
                  _detail(
                    'Thời gian',
                    DateTimeUtils.formatDateTime(
                      _payment?['paidAt'] ?? _payment?['createdAt'],
                    ),
                  ),
                  if (_pending) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _loading ? null : _refreshStatus,
                        icon: const Icon(Icons.sync),
                        label: const Text('Kiểm tra lại trạng thái'),
                      ),
                    ),
                    if (widget.checkoutUrl != null) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 48,
                        child: TextButton.icon(
                          onPressed: _openCheckout,
                          icon: const Icon(Icons.open_in_browser),
                          label: const Text('Mở lại trang PayOS'),
                        ),
                      ),
                    ],
                  ],
                  if (_success && widget.testId != null) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: () =>
                            context.go('/courses/${widget.testId}'),
                        child: const Text('Quay lại đề thi để làm bài'),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    ),
  );

  Widget _detail(String label, String value, {bool mono = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(color: EditorialColors.muted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: mono ? EditorialTypography.technical() : null,
          ),
        ),
      ],
    ),
  );

  String _statusLabel(String status) => switch (status) {
    'SUCCESS' => 'Giao dịch thành công',
    'PENDING' => 'Đang chờ thanh toán',
    'EXPIRED' => 'Giao dịch đã hết hạn',
    'CANCELLED' => 'Giao dịch đã hủy',
    'FAILED' => 'Giao dịch thất bại',
    _ => 'Trạng thái: $status',
  };
}
