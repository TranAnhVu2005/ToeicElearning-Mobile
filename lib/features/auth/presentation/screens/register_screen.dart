import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/utils/error_utils.dart';
import '../../../../core/utils/role_utils.dart';
import '../../../../core/utils/validators.dart';
import '../../application/auth_controller.dart';
import '../widgets/auth_shared_widgets.dart';

/// Màn hình Đăng ký tài khoản mới với kiểm tra hợp lệ Email, SĐT và xác nhận mật khẩu.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showPassword = false;
  bool _showConfirm = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      await ref
          .read(authControllerProvider.notifier)
          .signIn(
            () => repo.register({
              'userName': _name.text.trim(),
              'userEmail': _email.text.trim(),
              'userNumberphone': _phone.text.trim(),
              'userPassword': _password.text,
            }),
          );
      if (mounted) {
        final user = ref.read(authControllerProvider).valueOrNull;
        context.go(RoleUtils.isAdmin(user) ? '/admin/dashboard' : '/');
      }
    } catch (error) {
      if (mounted) setState(() => _error = parseApiError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Đăng ký tài khoản')),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AuthNunaWelcomeBanner(
                    assetPath: AppAssets.tobyHoldingHeart,
                    boldPrefix: 'Làm bạn cùng Nuna! ',
                    message:
                        'Tạo tài khoản để luyện đề và theo dõi tiến độ học tiếng Anh nhé!',
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    AuthNotice(_error!, danger: true),
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        height: 48,
                        child: TextButton(
                          onPressed: _busy ? null : _submit,
                          child: const Text('Thử lại'),
                        ),
                      ),
                    ),
                  ],
                  TextFormField(
                    controller: _name,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Họ và tên'),
                    validator: (v) => Validators.required(v ?? ''),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) => (v ?? '').trim().isEmpty
                        ? 'Vui lòng nhập đầy đủ thông tin.'
                        : Validators.emailAddress(v ?? ''),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Số điện thoại',
                    ),
                    validator: (v) => (v ?? '').trim().isEmpty
                        ? 'Vui lòng nhập đầy đủ thông tin.'
                        : Validators.phoneNumber(v ?? ''),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: !_showPassword,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu',
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? 'Ẩn mật khẩu'
                            : 'Hiện mật khẩu',
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                      ),
                    ),
                    validator: (v) => (v ?? '').isEmpty
                        ? 'Vui lòng nhập đầy đủ thông tin.'
                        : Validators.password(v ?? ''),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _confirm,
                    obscureText: !_showConfirm,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _busy ? null : _submit(),
                    decoration: InputDecoration(
                      labelText: 'Xác nhận mật khẩu',
                      suffixIcon: IconButton(
                        tooltip: _showConfirm ? 'Ẩn mật khẩu' : 'Hiện mật khẩu',
                        onPressed: () =>
                            setState(() => _showConfirm = !_showConfirm),
                        icon: Icon(
                          _showConfirm
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                      ),
                    ),
                    validator: (v) {
                      if ((v ?? '').isEmpty) {
                        return 'Vui lòng nhập đầy đủ thông tin.';
                      }
                      return v == _password.text
                          ? null
                          : 'Mật khẩu xác nhận không khớp.';
                    },
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Đăng ký'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: TextButton(
                      onPressed: () => context.go('/login'),
                      child: const Text('Đã có tài khoản? Đăng nhập'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
