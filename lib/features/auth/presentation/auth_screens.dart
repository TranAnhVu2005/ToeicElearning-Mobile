import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/env.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/role_utils.dart';
import '../../../core/utils/validators.dart';
import '../application/auth_controller.dart';

/// Màn hình Đăng nhập hỗ trợ Email/Số điện thoại + Mật khẩu và Google OAuth (`idToken`),
/// đồng thời hiển thị thông báo rõ ràng khi tài khoản bị khóa (`locked=true` hoặc mã lỗi `2009`).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.locked = false, this.fromLocation});

  final bool locked;
  final String? fromLocation;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  bool _lastAttemptGoogle = false;
  String? _error;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  void _navigateAfterAuth() {
    final raw = widget.fromLocation;
    if (raw != null && raw.isNotEmpty) {
      final decoded = Uri.decodeComponent(raw);
      if (decoded.startsWith('/')) {
        context.go(decoded);
        return;
      }
    }
    final user = ref.read(authControllerProvider).valueOrNull;
    context.go(RoleUtils.isAdmin(user) ? '/admin/dashboard' : '/');
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _lastAttemptGoogle = false;
      _error = null;
    });
    try {
      final repository = ref.read(authRepositoryProvider);
      await ref
          .read(authControllerProvider.notifier)
          .signIn(
            () => repository.login(_identifier.text.trim(), _password.text),
          );
      if (mounted) _navigateAfterAuth();
    } catch (error) {
      if (mounted) {
        setState(() => _error = parseApiError(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    setState(() {
      _busy = true;
      _lastAttemptGoogle = true;
      _error = null;
    });
    try {
      final clientId = Env.googleServerClientId;
      final signIn = GoogleSignIn(
        serverClientId: clientId.isEmpty ? null : clientId,
      );
      final account = await signIn.signIn();
      // Người dùng chủ động đóng hộp thoại chọn tài khoản Google → hủy im lặng, không báo lỗi.
      if (account == null) {
        return;
      }
      final token = (await account.authentication).idToken;
      if (token == null || token.isEmpty) {
        throw StateError(
          'Không lấy được Google idToken. Vui lòng kiểm tra cấu hình OAuth.',
        );
      }
      final repository = ref.read(authRepositoryProvider);
      await ref
          .read(authControllerProvider.notifier)
          .signIn(() => repository.google(token));
      if (mounted) _navigateAfterAuth();
    } catch (error) {
      if (mounted) setState(() => _error = parseApiError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: EditorialColors.surface,
    appBar: AppBar(title: const Text('TOEIC ELearning')),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.asset(
                        AppAssets.heroToeic980,
                        height: (constraints.maxHeight * .2).clamp(120, 190),
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const _NunaWelcomeBanner(
                      assetPath: AppAssets.tobyMainCheering,
                      boldPrefix: 'Cún Nuna chào bạn! ',
                      message: 'Đăng nhập để giữ chuỗi Streak hôm nay nhé!',
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'TOEIC LEARNING',
                      style: TextStyle(
                        color: EditorialColors.accent,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Chào mừng trở lại!',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: EditorialColors.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Đăng nhập bằng Email hoặc Số điện thoại',
                      style: TextStyle(
                        color: EditorialColors.muted,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (widget.locked)
                      const _Notice(
                        'Tài khoản của bạn đã bị khóa, vui lòng liên hệ quản trị viên.',
                        danger: true,
                      ),
                    if (_error != null) ...[
                      _Notice(_error!, danger: true),
                      Align(
                        alignment: Alignment.centerRight,
                        child: SizedBox(
                          height: 48,
                          child: TextButton(
                            onPressed: _busy
                                ? null
                                : (_lastAttemptGoogle ? _google : _submit),
                            child: const Text('Thử lại'),
                          ),
                        ),
                      ),
                    ],
                    TextFormField(
                      controller: _identifier,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Email hoặc Số điện thoại',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                      validator: (v) => Validators.required(v ?? ''),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _password,
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _busy ? null : _submit(),
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        prefixIcon: const Icon(Icons.lock_outline),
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
                      validator: (v) => Validators.required(v ?? ''),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Đăng nhập'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        Expanded(child: Divider()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'Hoặc tiếp tục với',
                            style: TextStyle(color: EditorialColors.muted),
                          ),
                        ),
                        Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _google,
                        icon: const Icon(Icons.account_circle_outlined),
                        label: const Text('Đăng nhập bằng Google'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 48,
                      child: TextButton(
                        onPressed: () => context.go('/register'),
                        child: const Text('Chưa có tài khoản? Đăng ký ngay'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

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
                  const _NunaWelcomeBanner(
                    assetPath: AppAssets.tobyHoldingHeart,
                    boldPrefix: 'Làm bạn cùng Nuna! ',
                    message:
                        'Tạo tài khoản để luyện đề và theo dõi tiến độ học tiếng Anh nhé!',
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    _Notice(_error!, danger: true),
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

class _NunaWelcomeBanner extends StatelessWidget {
  const _NunaWelcomeBanner({
    required this.assetPath,
    required this.boldPrefix,
    required this.message,
  });

  final String assetPath;
  final String boldPrefix;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: EditorialColors.accentSoft,
      border: Border.all(color: EditorialColors.lineLight),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      children: [
        Image.asset(assetPath, width: 34, height: 34, fit: BoxFit.contain),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: boldPrefix,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: EditorialColors.accent,
              ),
              children: [
                TextSpan(
                  text: message,
                  style: const TextStyle(
                    fontWeight: FontWeight.w400,
                    color: EditorialColors.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.danger = false});
  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: danger ? Colors.red.shade50 : Colors.blue.shade50,
      border: Border.all(
        color: danger ? EditorialColors.danger : EditorialColors.accent,
      ),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(text),
  );
}
