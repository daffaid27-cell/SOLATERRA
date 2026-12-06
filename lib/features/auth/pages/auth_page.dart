// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/auth/services/auth_service.dart';

enum AuthScreenMode { login, register, forgotPassword }

/// Halaman autentikasi resmi SOLATERRA (Login, Daftar Akun, Lupa Password)
/// menggunakan identitas warna hijau hutan & krem botanikal, responsif Android & Web.
class AuthPage extends StatefulWidget {
  final AuthGateway authGateway;
  final Future<void> Function(AuthAccount account)? onAuthenticated;
  final AuthScreenMode initialMode;
  final VoidCallback? onBackToWelcome;

  const AuthPage({
    super.key,
    required this.authGateway,
    this.onAuthenticated,
    this.initialMode = AuthScreenMode.login,
    this.onBackToWelcome,
  });

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  static const Color _forestGreen = Color(0xFF24543A);
  static const Color _botanicalCream = Color(0xFFF4F1E7);

  final _formKey = GlobalKey<FormState>();
  final _fullNameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  late AuthScreenMode _mode;
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void didUpdateWidget(covariant AuthPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialMode != oldWidget.initialMode) {
      _mode = widget.initialMode;
    }
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _switchMode(AuthScreenMode nextMode) {
    if (_isSubmitting) return;
    setState(() {
      _mode = nextMode;
      _errorMessage = null;
      _successMessage = null;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      switch (_mode) {
        case AuthScreenMode.login:
          final account = await widget.authGateway.signIn(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
          );
          if (!mounted) return;
          if (widget.onAuthenticated != null) {
            await widget.onAuthenticated!(account);
          }
          break;

        case AuthScreenMode.register:
          final outcome = await widget.authGateway.signUp(
            fullName: _fullNameCtrl.text.trim(),
            username: _usernameCtrl.text.trim(),
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
          );
          if (!mounted) return;
          if (outcome.account != null && !outcome.requiresEmailVerification) {
            if (widget.onAuthenticated != null) {
              await widget.onAuthenticated!(outcome.account!);
            }
          } else {
            setState(() {
              _successMessage = outcome.message;
              _mode = AuthScreenMode.login;
              _passwordCtrl.clear();
              _confirmPasswordCtrl.clear();
            });
          }
          break;

        case AuthScreenMode.forgotPassword:
          await widget.authGateway.sendPasswordReset(_emailCtrl.text.trim());
          if (!mounted) return;
          setState(() {
            _successMessage =
                'Tautan reset password telah dikirim ke ${_emailCtrl.text.trim()}. Periksa kotak masuk atau folder spam Anda.';
          });
          break;
      }
    } on SolaterraAuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      final classified = AuthErrorClassifier.classify(e);
      setState(() => _errorMessage = classified.message);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final configured = widget.authGateway.isConfigured;

    return Scaffold(
      backgroundColor: _botanicalCream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.onBackToWelcome != null) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('auth_back_to_welcome_button'),
                        onPressed: _isSubmitting ? null : widget.onBackToWelcome,
                        style: TextButton.styleFrom(
                          foregroundColor: _forestGreen,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text(
                          'Kembali',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  _buildBrandHeader(),
                  const SizedBox(height: 20),

                  if (!configured) ...[
                    Container(
                      key: const Key('auth_unconfigured_banner'),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8E1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFD97706).withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            color: Color(0xFF92400E),
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Konfigurasi Supabase belum tersedia pada build ini. Atur SUPABASE_URL dan SUPABASE_ANON_KEY melalui GitHub Secrets (untuk Vercel) atau --dart-define sesuai .env.example agar Login & Daftar Akun dapat digunakan.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF78350F),
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: _forestGreen.withValues(alpha: 0.08),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildModeSwitcher(),
                          const SizedBox(height: 16),

                          Text(
                            _modeTitle,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _forestGreen,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _modeSubtitle,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 16),

                          if (_errorMessage != null) ...[
                            _buildBanner(
                              key: const Key('auth_error_banner'),
                              message: _errorMessage!,
                              isError: true,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_successMessage != null) ...[
                            _buildBanner(
                              key: const Key('auth_success_banner'),
                              message: _successMessage!,
                              isError: false,
                            ),
                            const SizedBox(height: 12),
                          ],

                          if (_mode == AuthScreenMode.register) ...[
                            TextFormField(
                              key: const Key('auth_fullname_field'),
                              controller: _fullNameCtrl,
                              enabled: !_isSubmitting,
                              textCapitalization: TextCapitalization.words,
                              decoration: _inputDecoration(
                                label: 'Nama Lengkap',
                                hint: 'Contoh: Budi Santoso',
                                icon: Icons.person_outline_rounded,
                              ),
                              validator: AuthValidators.validateFullName,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const Key('auth_username_field'),
                              controller: _usernameCtrl,
                              enabled: !_isSubmitting,
                              decoration: _inputDecoration(
                                label: 'Username Unik',
                                hint: 'Contoh: petani muda',
                                icon: Icons.alternate_email_rounded,
                              ),
                              validator: AuthValidators.validateUsername,
                            ),
                            const SizedBox(height: 12),
                          ],

                          TextFormField(
                            key: const Key('auth_email_field'),
                            controller: _emailCtrl,
                            enabled: !_isSubmitting,
                            keyboardType: TextInputType.emailAddress,
                            decoration: _inputDecoration(
                              label: 'Email',
                              hint: 'nama@email.com',
                              icon: Icons.email_outlined,
                            ),
                            validator: AuthValidators.validateEmail,
                          ),

                          if (_mode != AuthScreenMode.forgotPassword) ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const Key('auth_password_field'),
                              controller: _passwordCtrl,
                              enabled: !_isSubmitting,
                              obscureText: _obscurePassword,
                              decoration: _inputDecoration(
                                label: 'Password',
                                hint: 'Minimal 6 karakter',
                                icon: Icons.lock_outline_rounded,
                                suffix: IconButton(
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 19,
                                  ),
                                ),
                              ),
                              validator: AuthValidators.validatePassword,
                            ),
                          ],

                          if (_mode == AuthScreenMode.register) ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const Key('auth_confirm_password_field'),
                              controller: _confirmPasswordCtrl,
                              enabled: !_isSubmitting,
                              obscureText: _obscureConfirm,
                              decoration: _inputDecoration(
                                label: 'Konfirmasi Password',
                                hint: 'Ulangi password Anda',
                                icon: Icons.verified_user_outlined,
                                suffix: IconButton(
                                  onPressed: () => setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  ),
                                  icon: Icon(
                                    _obscureConfirm
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 19,
                                  ),
                                ),
                              ),
                              validator: (v) =>
                                  AuthValidators.validateConfirmPassword(
                                    v,
                                    _passwordCtrl.text,
                                  ),
                            ),
                          ],

                          if (_mode == AuthScreenMode.login) ...[
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                key: const Key('auth_forgot_password_button'),
                                onPressed: _isSubmitting
                                    ? null
                                    : () => _switchMode(
                                        AuthScreenMode.forgotPassword,
                                      ),
                                child: const Text(
                                  'Lupa Password?',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: _forestGreen,
                                  ),
                                ),
                              ),
                            ),
                          ] else
                            const SizedBox(height: 16),

                          ElevatedButton(
                            key: const Key('auth_submit_button'),
                            onPressed: _isSubmitting ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _forestGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _submitButtonLabel,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),

                          if (_mode == AuthScreenMode.forgotPassword) ...[
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => _switchMode(AuthScreenMode.login),
                              child: const Text(
                                'Kembali ke Halaman Masuk',
                                style: TextStyle(
                                  color: _forestGreen,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBrandHeader() {
    return Column(
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF24543A), Color(0xFF3E7B57)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: _forestGreen.withValues(alpha: 0.25),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(Icons.eco_rounded, color: Colors.white, size: 36),
        ),
        const SizedBox(height: 12),
        const Text(
          'SOLATERRA',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
            color: _forestGreen,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Manajemen Budidaya Solanaceae Terintegrasi Cloud',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: Colors.black54),
        ),
      ],
    );
  }

  Widget _buildModeSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _botanicalCream,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _modeTab(
              key: const Key('auth_tab_login'),
              label: 'Masuk',
              selected: _mode == AuthScreenMode.login,
              onTap: () => _switchMode(AuthScreenMode.login),
            ),
          ),
          Expanded(
            child: _modeTab(
              key: const Key('auth_tab_register'),
              label: 'Daftar Akun',
              selected: _mode == AuthScreenMode.register,
              onTap: () => _switchMode(AuthScreenMode.register),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeTab({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? _forestGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : _forestGreen,
          ),
        ),
      ),
    );
  }

  Widget _buildBanner({
    required Key key,
    required String message,
    required bool isError,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFFEBEE) : const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (isError ? const Color(0xFFC62828) : const Color(0xFF1B7F46))
              .withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            size: 18,
            color: isError ? const Color(0xFFB71C1C) : const Color(0xFF1B7F46),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isError
                    ? const Color(0xFFB71C1C)
                    : const Color(0xFF1B5E20),
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 20, color: _forestGreen),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFFAF9F4),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _forestGreen, width: 1.5),
      ),
    );
  }

  String get _modeTitle {
    switch (_mode) {
      case AuthScreenMode.login:
        return 'Masuk ke Akun Anda';
      case AuthScreenMode.register:
        return 'Buat Akun SOLATERRA';
      case AuthScreenMode.forgotPassword:
        return 'Reset Password';
    }
  }

  String get _modeSubtitle {
    switch (_mode) {
      case AuthScreenMode.login:
        return 'Masuk dengan email dan password untuk menyinkronkan data budidaya Anda.';
      case AuthScreenMode.register:
        return 'Simpan data tanaman, analisis AI, dan riwayat budidaya lintas perangkat.';
      case AuthScreenMode.forgotPassword:
        return 'Masukkan email akun Anda untuk menerima tautan pengaturan ulang password.';
    }
  }

  String get _submitButtonLabel {
    switch (_mode) {
      case AuthScreenMode.login:
        return 'Masuk';
      case AuthScreenMode.register:
        return 'Daftar Akun';
      case AuthScreenMode.forgotPassword:
        return 'Kirim Tautan Reset';
    }
  }
}
