import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../../services/api_client.dart';
import '../../state/auth_state.dart';
import '../../theme/app_theme.dart';

enum _Step { email, code, password }

/// Quên mật khẩu: nhập email → nhập mã 6 số backend gửi qua email → đặt mật
/// khẩu mới (`/auth/password/forgot|verify-code|reset`).
///
/// Ba bước nằm trong một màn (không push ba route) để nút back lùi từng bước
/// mà vẫn giữ email/mã đã nhập. Xong thì pop kèm email để màn đăng nhập điền
/// sẵn — backend đã thu hồi mọi phiên nên phải đăng nhập lại.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  // Backend lặng lẽ bỏ qua lần xin mã thứ hai trong 60 giây — đếm ngược đúng
  // chừng đó để nút "Gửi lại" không bấm được mà chẳng có mã nào tới.
  static const _resendCooldown = 60;

  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(
    text: widget.initialEmail,
  );
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  _Step _step = _Step.email;
  bool _busy = false;
  bool _obscure = true;
  int _resendLeft = 0;
  Timer? _resendTimer;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendLeft = _resendCooldown);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _resendLeft--);
      if (_resendLeft <= 0) timer.cancel();
    });
  }

  /// Chạy một lần gọi API, khoá nút và báo lỗi bằng snackbar. Trả về `true`
  /// khi thành công.
  Future<bool> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      return true;
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(errorSnackBar(e.message));
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await _run(
      () => AuthController.instance.requestPasswordReset(_emailController.text),
    );
    if (!ok || !mounted) return;
    _codeController.clear();
    setState(() => _step = _Step.code);
    _startCooldown();
  }

  Future<void> _resendCode() async {
    final ok = await _run(
      () => AuthController.instance.requestPasswordReset(_emailController.text),
    );
    if (!ok || !mounted) return;
    // Mã mới làm mã cũ mất hiệu lực — xoá ô để khỏi gửi nhầm mã cũ.
    _codeController.clear();
    _startCooldown();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.forgotCodeResent)));
  }

  Future<void> _verifyCode() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await _run(
      () => AuthController.instance.verifyResetCode(
        email: _emailController.text,
        otp: _codeController.text,
      ),
    );
    if (ok && mounted) setState(() => _step = _Step.password);
  }

  Future<void> _resetPassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    var codeRejected = false;
    final ok = await _run(() async {
      try {
        await AuthController.instance.resetPassword(
          email: _emailController.text,
          otp: _codeController.text,
          newPassword: _passwordController.text,
        );
      } on ApiException catch (e) {
        codeRejected = e.statusCode == 400;
        rethrow;
      }
    });
    if (!mounted) return;
    if (!ok) {
      // Mã hết hạn trong lúc nhập mật khẩu → quay lại bước mã để xin mã mới.
      if (codeRejected) setState(() => _step = _Step.code);
      return;
    }
    Navigator.of(context).pop(_emailController.text.trim());
  }

  void _back() {
    if (_busy) return;
    switch (_step) {
      case _Step.email:
        Navigator.of(context).pop();
      case _Step.code:
        setState(() => _step = _Step.email);
      case _Step.password:
        setState(() => _step = _Step.code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (icon, title, subtitle) = switch (_step) {
      _Step.email => (
        Icons.lock_reset_rounded,
        l10n.forgotTitle,
        l10n.forgotEmailSubtitle,
      ),
      _Step.code => (
        Icons.mark_email_read_outlined,
        l10n.forgotCodeTitle,
        l10n.forgotCodeSubtitle(_emailController.text.trim()),
      ),
      _Step.password => (
        Icons.password_rounded,
        l10n.forgotNewPasswordTitle,
        l10n.forgotNewPasswordSubtitle,
      ),
    };

    return PopScope(
      // Back hệ thống / vuốt back lùi một bước, chỉ bước đầu mới rời màn.
      canPop: _step == _Step.email && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: BackButton(onPressed: _busy ? null : _back),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Center(child: Icon(icon, size: 64, color: AppColors.primary)),
                  const SizedBox(height: 24),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 32),
                  ...switch (_step) {
                    _Step.email => _emailStep(context),
                    _Step.code => _codeStep(context),
                    _Step.password => _passwordStep(context),
                  },
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _emailStep(BuildContext context) => [
    TextFormField(
      key: const ValueKey('forgot-email'),
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      autofocus: _emailController.text.isEmpty,
      decoration: InputDecoration(
        hintText: context.l10n.fieldEmail,
        prefixIcon: const Icon(Icons.mail_outline),
      ),
      validator: (v) =>
          (v == null || !v.contains('@')) ? context.l10n.invalidEmail : null,
      onFieldSubmitted: (_) => _busy ? null : _sendCode(),
    ),
    const SizedBox(height: 24),
    _primaryButton(context.l10n.forgotSendCode, _sendCode),
  ];

  List<Widget> _codeStep(BuildContext context) => [
    TextFormField(
      key: const ValueKey('forgot-code'),
      controller: _codeController,
      keyboardType: TextInputType.number,
      autofocus: true,
      // iOS gợi ý mã từ Mail/Tin nhắn ngay trên bàn phím.
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      maxLength: 6,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 22, letterSpacing: 8),
      decoration: InputDecoration(
        hintText: context.l10n.fieldResetCode,
        hintStyle: const TextStyle(fontSize: 15, letterSpacing: 0),
        counterText: '',
      ),
      validator: (v) =>
          (v == null || v.length != 6) ? context.l10n.invalidResetCode : null,
      onFieldSubmitted: (_) => _busy ? null : _verifyCode(),
    ),
    const SizedBox(height: 24),
    _primaryButton(context.l10n.forgotContinue, _verifyCode),
    const SizedBox(height: 12),
    TextButton(
      onPressed: _busy || _resendLeft > 0 ? null : _resendCode,
      child: Text(
        _resendLeft > 0
            ? context.l10n.forgotResendIn(_resendLeft)
            : context.l10n.forgotResend,
      ),
    ),
    TextButton(
      onPressed: _busy ? null : () => setState(() => _step = _Step.email),
      child: Text(context.l10n.forgotChangeEmail),
    ),
  ];

  List<Widget> _passwordStep(BuildContext context) => [
    TextFormField(
      key: const ValueKey('forgot-password'),
      controller: _passwordController,
      obscureText: _obscure,
      autofocus: true,
      autofillHints: const [AutofillHints.newPassword],
      decoration: InputDecoration(
        hintText: context.l10n.fieldNewPassword,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          icon: Icon(
            _obscure
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: AppColors.textSecondary,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
      // Cùng giới hạn với backend (8–72) để khỏi tốn một lượt mã cho lỗi 400.
      validator: (v) {
        if (v == null || v.length < 8) return context.l10n.passwordTooShort;
        if (v.length > 72) return context.l10n.passwordTooLong;
        return null;
      },
    ),
    const SizedBox(height: 16),
    TextFormField(
      key: const ValueKey('forgot-confirm'),
      controller: _confirmController,
      obscureText: _obscure,
      decoration: InputDecoration(
        hintText: context.l10n.fieldConfirmPassword,
        prefixIcon: const Icon(Icons.lock_outline),
      ),
      validator: (v) =>
          v != _passwordController.text ? context.l10n.passwordMismatch : null,
      onFieldSubmitted: (_) => _busy ? null : _resetPassword(),
    ),
    const SizedBox(height: 24),
    _primaryButton(context.l10n.forgotSubmit, _resetPassword),
  ];

  Widget _primaryButton(String label, VoidCallback onPressed) => ElevatedButton(
    onPressed: _busy ? null : onPressed,
    child: _busy
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: Colors.white,
            ),
          )
        : Text(label),
  );
}
