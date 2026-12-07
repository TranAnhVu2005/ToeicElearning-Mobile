import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/editorial_colors.dart';
import '../../auth/application/auth_controller.dart';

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

class _PaymentResultScreenState extends ConsumerState<PaymentResultScreen> {
  Map<String, dynamic>? _payment;
  Object? _error;
  bool _loading = true, _openedCheckout = false;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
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
      // The server status endpoint is the source of truth; redirect query status is ignored.
      _payment = await ref
          .read(authRepositoryProvider)
          .paymentStatus(widget.transactionReference);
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
      _notice('Liên kết thanh toán không hợp lệ.');
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      if (!opened && mounted) _notice('Không mở được trang thanh toán PayOS.');
    } catch (e) {
      if (mounted) _notice('Không mở được trang thanh toán: $e');
    }
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String get _status =>
      (_payment?['status'] ?? _payment?['transactionStatus'] ?? 'UNKNOWN')
          .toString()
          .toUpperCase();
  bool get _pending =>
      _status == 'PENDING' ||
      _status == 'PENDING_PAYMENT' ||
      _status == 'PROCESSING';
  bool get _success =>
      _status == 'PAID' || _status == 'SUCCESS' || _status == 'COMPLETED';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Kết quả thanh toán'),
      leading: IconButton(
        tooltip: 'Quay lại',
        onPressed: () => context.go(
          widget.testId == null ? '/profile' : '/courses/${widget.testId}',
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
                            const Text(
                              'Chưa thể đồng bộ trạng thái giao dịch.',
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _refreshStatus,
                              child: const Text('Thử lại'),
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
                              ? Colors.green
                              : _pending
                              ? Colors.orange
                              : Colors.red,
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
                          (_payment?['productName'] ??
                                  _payment?['description'] ??
                                  'Giao dịch PayOS')
                              .toString(),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _formatAmount(
                            _payment?['amountVnd'] ?? _payment?['amount'],
                          ),
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            color: EditorialColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _detail('Mã giao dịch', widget.transactionReference),
                  _detail(
                    'Mã đơn PayOS',
                    _payment?['payosOrderCode']?.toString() ?? '—',
                  ),
                  _detail(
                    'Thời gian',
                    (_payment?['createdAt'] ?? _payment?['updatedAt'] ?? '')
                        .toString(),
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
                    if (widget.checkoutUrl != null)
                      TextButton.icon(
                        onPressed: _openCheckout,
                        icon: const Icon(Icons.open_in_browser),
                        label: const Text('Mở lại trang PayOS'),
                      ),
                  ],
                  if (_success && widget.testId != null) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: () =>
                            context.go('/courses/${widget.testId}'),
                        child: const Text('Quay lại đề thi'),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    ),
  );

  Widget _detail(String label, String value) => Padding(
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
        Expanded(child: Text(value, textAlign: TextAlign.end)),
      ],
    ),
  );

  String _formatAmount(dynamic value) {
    final amount = (value as num?)?.toInt();
    if (amount == null) return '—';
    final digits = amount.toString().split('').reversed.toList();
    final grouped = <String>[];
    for (var i = 0; i < digits.length; i += 3) {
      grouped.add(digits.skip(i).take(3).toList().reversed.join());
    }
    return '${grouped.reversed.join('.')} ₫';
  }

  String _statusLabel(String status) => switch (status) {
    'PAID' || 'SUCCESS' || 'COMPLETED' => 'Giao dịch thành công',
    'PENDING' || 'PENDING_PAYMENT' || 'PROCESSING' => 'Đang chờ thanh toán',
    'EXPIRED' => 'Giao dịch đã hết hạn',
    'CANCELLED' || 'CANCELED' => 'Giao dịch đã hủy',
    'FAILED' => 'Giao dịch thất bại',
    _ => 'Trạng thái: $status',
  };
}
