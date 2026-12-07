import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../services/api_client.dart';
import '../../services/google_auth.dart';
import '../../state/auth_state.dart';
import '../../theme/app_theme.dart';
import '../main_shell.dart';
import 'complete_phone_screen.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';
import 'visitor_transfer_dialog.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  bool _showingTransferPrompt = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await _runLogin(() async {
      await AuthController.instance.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
      return true;
    });
  }

  void _leaveLoginScreen() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      // Được mở như một "cổng đăng nhập" — trả về nơi đã gọi.
      navigator.pop(true);
    } else {
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainShell()),
        (route) => false,
      );
    }
  }

  Future<void> _forgotPassword() async {
    final email = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(
          initialEmail: _emailController.text.trim(),
        ),
      ),
    );
    if (email == null || !mounted) return;
    // Đổi xong không tự đăng nhập (backend không trả token và đã thu hồi mọi
    // phiên) — điền sẵn email để chỉ còn gõ mật khẩu mới.
    _emailController.text = email;
    _passwordController.clear();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.l10n.passwordResetDone)));
  }

  Future<void> _loginWithGoogle() => _runLogin(
    AuthController.instance.signInWithGoogle,
    completePhone: true,
  );

  Future<void> _runLogin(
    Future<bool> Function() signIn, {
    bool completePhone = false,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!await _authenticate(signIn) || !mounted) return;
      if (completePhone && !await CompletePhoneScreen.ensure(context)) return;
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final success = context.l10n.loginSuccess;
      _leaveLoginScreen();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(success)));
    } on GoogleNoAccountException catch (e) {
      if (mounted) await _offerAddGoogleAccount(e.message);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(errorSnackBar(e.message));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Máy chưa có tài khoản Google: mở thẳng màn thêm tài khoản của Android.
  Future<void> _offerAddGoogleAccount(String message) async {
    final l10n = context.l10n;
    final add = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(MaterialLocalizations.of(dialogContext).cancelButtonLabel),
          ),
          FilledButton(
            key: const ValueKey('add-google-account'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.googleAddAccount),
          ),
        ],
      ),
    );
    if (add != true || !mounted) return;
    if (!await GoogleAuth.openAddGoogleAccount() && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(errorSnackBar(message));
    }
  }

  Future<bool> _authenticate(Future<bool> Function() signIn) async {
    while (mounted) {
      try {
        return await signIn();
      } on ApiException catch (error) {
        final challengeId = error.visitorTransferChallengeId;
        if (challengeId == null) rethrow;
        if (!mounted) return false;
        setState(() => _showingTransferPrompt = true);
        final result = await showDialog<VisitorTransferResult>(
          context: context,
          barrierDismissible: false,
          builder: (_) => VisitorTransferDialog(challengeId: challengeId),
        );
        if (!mounted) return false;
        setState(() => _showingTransferPrompt = false);
        if (result != VisitorTransferResult.retry) {
          return result == VisitorTransferResult.confirmed;
        }
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // AppBar trong suốt, không tiêu đề: chỉ để lấy nút back. Màn hình này
      // luôn được push (từ AuthController.ensureLoggedIn), nên không có nút
      // quay lại thì khách bị kẹt, phải đăng nhập mới thoát ra được.
      // AppBar tự ẩn nút khi không pop được, nên đây vẫn an toàn nếu sau này
      // có luồng mở thẳng vào màn đăng nhập.
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Trước là 40; AppBar đã chiếm phần khoảng thở phía trên.
                const SizedBox(height: 8),
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  context.l10n.loginWelcome,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.loginSubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: InputDecoration(
                    hintText: context.l10n.fieldEmail,
                    prefixIcon: const Icon(Icons.mail_outline),
                  ),
                  validator: (v) => (v == null || !v.contains('@'))
                      ? context.l10n.invalidEmail
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    hintText: context.l10n.fieldPassword,
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: AppColors.textSecondary,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  // Backend đặt tối thiểu 8 ký tự — chặn ngay ở đây để khỏi
                  // đi một vòng mạng chỉ để nhận lỗi 400.
                  validator: (v) => (v == null || v.length < 8)
                      ? context.l10n.passwordTooShort
                      : null,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy ? null : _forgotPassword,
                    child: Text(context.l10n.forgotPassword),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _busy ? null : _login,
                  child: _busy && !_showingTransferPrompt
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Text(context.l10n.login),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        context.l10n.orContinueWith,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  // Khoá chung với nút đăng nhập email: hai luồng cùng ghi
                  // phiên, không cho chạy chồng.
                  onPressed: _busy ? null : _loginWithGoogle,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.divider, width: 1.4),
                    foregroundColor: AppColors.textPrimary,
                  ),
                  icon: Image.asset(
                    'assets/images/google_logo.png',
                    width: 22,
                    height: 22,
                  ),
                  label: Text(
                    context.l10n.continueWithGoogle,
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      context.l10n.noAccount,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const RegisterScreen()),
                      ),
                      child: Text(
                        context.l10n.registerNow,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

}
