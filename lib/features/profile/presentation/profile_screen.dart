import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/env.dart';
import '../../../core/utils/validators.dart';
import '../../../core/theme/editorial_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../auth/application/auth_controller.dart';
import '../data/profile_repository.dart';
import '../../payments/data/payments_repository.dart';
import '../../results/data/results_repository.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  int _tab = 0;
  List<Map<String, dynamic>>? _rows;
  bool _loading = false;
  Object? _error;
  int _paymentPage = 1;
  bool _hasNextPaymentPage = true;
  String? _historyMode;
  String? _historyTestId;

  Future<void> _loadList() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _rows = _tab == 2
          ? await ref.read(resultsRepositoryProvider).history(testId: _historyTestId)
          : await ref.read(paymentsRepositoryProvider).history(page: _paymentPage);
      if (_tab == 3) _hasNextPaymentPage = _rows!.length == 10;
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Cá nhân')),
      body: SafeArea(
        child: auth.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorView(
            message: 'Không thể tải phiên đăng nhập.',
            onRetry: () => ref.read(authControllerProvider.notifier).restore(),
          ),
          data: (user) => user == null
              ? _signedOut(context)
              : RefreshIndicator(
                  onRefresh: () async {
                    if (_tab >= 2) {
                      await _loadList();
                    } else {
                      await ref
                          .read(authControllerProvider.notifier)
                          .refreshProfile();
                    }
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      _streak(user),
                      const SizedBox(height: 16),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var i = 0; i < 4; i++)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    [
                                      'Hồ sơ',
                                      'Bảo mật',
                                      'Lịch sử làm bài',
                                      'Lịch sử thanh toán',
                                    ][i],
                                  ),
                                  selected: _tab == i,
                                  onSelected: (_) async {
                                    setState(() {
                                      _tab = i;
                                      _rows = null;
                                    });
                                    if (i >= 2) await _loadList();
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_tab == 0 && user['role'] == 'ROLE_USER')
                        SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                context.push('/teacher/application'),
                            icon: const Icon(Icons.school_outlined),
                            label: const Text('Đăng ký Giáo viên'),
                          ),
                        ),
                      if (_tab == 0 && user['role'] == 'ROLE_ADMIN') ...[
                        for (final item in const [
                          ('Tổng quan quản trị', '/admin/dashboard'),
                          ('Quản lý người dùng', '/admin/users'),
                          ('Quản lý đề thi', '/admin/tests'),
                          ('Giao dịch PayOS', '/admin/payments'),
                          ('Hồ sơ Giáo viên', '/admin/teacher-applications'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: () => context.push(item.$2),
                                icon: const Icon(
                                  Icons.admin_panel_settings_outlined,
                                ),
                                label: Text(item.$1),
                              ),
                            ),
                          ),
                      ],
                      if (_tab == 0 && user['role'] == 'ROLE_USER')
                        const SizedBox(height: 12),
                      if (_tab == 0) _ProfileForm(user: user),
                      if (_tab == 1) _SecurityForm(user: user),
                      if (_tab >= 2) _historyTab(),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () => context.go('/contact'),
                          child: const Text('Liên hệ'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () async {
                            await ref
                                .read(authControllerProvider.notifier)
                                .signOut();
                            if (context.mounted) context.go('/login');
                          },
                          child: const Text('Đăng xuất'),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _signedOut(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [
      const SizedBox(height: 60),
      const EmptyView(message: 'Đăng nhập để xem hồ sơ cá nhân.'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => context.go('/login'),
            child: const Text('Đăng nhập'),
          ),
        ),
      ),
      TextButton(
        onPressed: () => context.go('/register'),
        child: const Text('Đăng ký ngay'),
      ),
    ],
  );

  Widget _streak(Map<String, dynamic> user) => Card(
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 24,
        runSpacing: 12,
        children: [
          _metric('Streak hiện tại', user['currentStreak']),
          _metric('Kỷ lục', user['highestStreak']),
          _metric('Điểm cao nhất', user['totalScore']),
        ],
      ),
    ),
  );
  Widget _metric(String label, dynamic value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '$value',
        style: const TextStyle(
          fontSize: 20,
          fontFeatures: EditorialTypography.tabularFigures,
        ),
      ),
      Text(label),
    ],
  );

  Widget _historyTab() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return ErrorView(message: 'Không tải được dữ liệu.', onRetry: _loadList);
    }
    if (_rows == null) {
      return Center(
        child: OutlinedButton(
          onPressed: _loadList,
          child: const Text('Tải dữ liệu'),
        ),
      );
    }
    if (_rows!.isEmpty) return const EmptyView(message: 'Chưa có dữ liệu.');
    final visibleRows = _tab == 2
        ? _rows!.where((row) {
            final partId = row['partId'];
            if (_historyMode == 'FULL') return partId == null;
            if (_historyMode == 'PART') return partId != null;
            return true;
          }).toList()
        : _rows!;
    return Column(
      children: [
        if (_tab == 2) ...[
          DropdownButtonFormField<String?>(
            initialValue: _historyMode,
            decoration: const InputDecoration(labelText: 'Chế độ làm bài'),
            items: const [
              DropdownMenuItem(value: null, child: Text('Tất cả')),
              DropdownMenuItem(value: 'FULL', child: Text('Full Test')),
              DropdownMenuItem(value: 'PART', child: Text('Luyện Part')),
            ],
            onChanged: (value) => setState(() => _historyMode = value),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            initialValue: _historyTestId,
            decoration: const InputDecoration(labelText: 'Lọc theo đề thi'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Tất cả đề thi')),
              for (final entry in {
                for (final row in _rows!)
                  if (row['testId'] != null)
                    row['testId'].toString():
                        (row['titleTest'] ?? 'Đề thi ${row['testId']}')
                            .toString(),
              }.entries)
                DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) {
              setState(() {
                _historyTestId = value;
                _rows = null;
              });
              _loadList();
            },
          ),
          const SizedBox(height: 12),
        ],
        if (_tab == 2 && visibleRows.isEmpty)
          const EmptyView(message: 'Không có kết quả phù hợp với bộ lọc.'),
        for (final row in visibleRows)
          Card(
            elevation: 0,
            child: ListTile(
              title: Text(
                (row['titleTest'] ??
                        row['productNameSnapshot'] ??
                        row['id'] ??
                        '')
                    .toString(),
              ),
              subtitle: Text(
                (row['status'] ?? row['createdAt'] ?? '').toString(),
              ),
              trailing: Text((row['score'] ?? row['amount'] ?? '').toString()),
            ),
          ),
        if (_tab == 3)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: _paymentPage <= 1 || _loading
                      ? null
                      : () {
                          setState(() => _paymentPage--);
                          _loadList();
                        },
                  child: const Text('Trước'),
                ),
              ),
              Text('Trang $_paymentPage'),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: !_hasNextPaymentPage || _loading
                      ? null
                      : () {
                          setState(() => _paymentPage++);
                          _loadList();
                        },
                  child: const Text('Tiếp'),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.user});
  final Map<String, dynamic> user;
  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _name = TextEditingController(
    text: '${widget.user['userName'] ?? ''}',
  );
  late final _email = TextEditingController(
    text: '${widget.user['userEmail'] ?? ''}',
  );
  late final _phone = TextEditingController(
    text: '${widget.user['userNumberphone'] ?? ''}',
  );
  String? _image;
  bool _busy = false;

  Future<void> _pickImage() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final bytes = await file.length();
    final ext = file.path.toLowerCase();
    if (bytes > 5 * 1024 * 1024 ||
        !(ext.endsWith('.jpg') ||
            ext.endsWith('.jpeg') ||
            ext.endsWith('.png'))) {
      if (mounted) {
        AppFeedback.toast(context, 'Chỉ nhận ảnh JPEG/PNG tối đa 5 MiB.');
      }
      return;
    }
    setState(() => _image = file.path);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty ||
        !Validators.email.hasMatch(_email.text.trim()) ||
        !Validators.phone.hasMatch(_phone.text.trim())) {
      AppFeedback.toast(context, 'Vui lòng kiểm tra lại thông tin hồ sơ.');
      return;
    }
    setState(() => _busy = true);
    try {
      final updated = await ref.read(profileRepositoryProvider).update(
        name: _name.text.trim(),
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        imagePath: _image,
      );
      await ref.read(authControllerProvider.notifier).setProfile(updated);
      if (mounted) AppFeedback.toast(context, 'Đã lưu thay đổi.');
    } catch (e) {
      if (mounted) AppFeedback.toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: Column(
          children: [
            if (_image != null)
              CircleAvatar(
                radius: 40,
                backgroundImage: FileImage(File(_image!)),
              )
            else
              CircleAvatar(
                radius: 40,
                backgroundImage: widget.user['userAvatar'] is String
                    ? NetworkImage(widget.user['userAvatar'] as String)
                    : null,
                child: widget.user['userAvatar'] == null
                    ? const Icon(Icons.person, size: 36)
                    : null,
              ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: _pickImage,
                child: const Text('Chọn ảnh đại diện'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _name,
        decoration: const InputDecoration(labelText: 'Họ và tên'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(labelText: 'Email'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        decoration: const InputDecoration(labelText: 'Số điện thoại'),
      ),
      const SizedBox(height: 16),
      SizedBox(
        height: 48,
        child: FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const CircularProgressIndicator()
              : const Text('Lưu thay đổi'),
        ),
      ),
    ],
  );
}

class _SecurityForm extends ConsumerStatefulWidget {
  const _SecurityForm({required this.user});
  final Map<String, dynamic> user;
  @override
  ConsumerState<_SecurityForm> createState() => _SecurityFormState();
}

class _SecurityFormState extends ConsumerState<_SecurityForm> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  Future<void> _submit() async {
    if (Validators.password(_new.text) != null ||
        _new.text != _confirm.text ||
        (widget.user['hasLocalPassword'] == true && _old.text.isEmpty)) {
      AppFeedback.toast(
        context,
        _new.text != _confirm.text
            ? 'Mật khẩu xác nhận không khớp.'
            : 'Vui lòng kiểm tra mật khẩu (6–100 ký tự).',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.user['hasLocalPassword'] == true) {
        await ref.read(profileRepositoryProvider).changePassword(_old.text, _new.text);
      } else if (widget.user['canSetLocalPassword'] == true) {
        final clientId = Env.googleServerClientId;
        final account = await GoogleSignIn(
          serverClientId: clientId.isEmpty ? null : clientId,
        ).signIn();
        final token = (await account?.authentication)?.idToken;
        if (token == null) throw StateError('Không lấy được Google idToken.');
        await ref.read(profileRepositoryProvider).setPassword(token, _new.text);
      } else {
        AppFeedback.toast(context, 'Tài khoản này không hỗ trợ đặt mật khẩu.');
        return;
      }
      await ref.read(authControllerProvider.notifier).signOut();
      if (mounted) context.go('/login');
    } catch (e) {
      if (mounted) AppFeedback.toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.user['hasLocalPassword'] == true)
        TextField(
          controller: _old,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Mật khẩu hiện tại'),
        ),
      const SizedBox(height: 12),
      TextField(
        controller: _new,
        maxLength: 100,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _confirm,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'Xác nhận mật khẩu'),
      ),
      const SizedBox(height: 16),
      SizedBox(
        height: 48,
        child: FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(
            widget.user['hasLocalPassword'] == true
                ? 'Đổi mật khẩu'
                : 'Đặt mật khẩu',
          ),
        ),
      ),
    ],
  );
}
