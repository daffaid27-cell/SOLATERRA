import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/auth/services/supabase_config.dart';

/// Exception terkontrol untuk proses autentikasi SOLATERRA.
class SolaterraAuthException implements Exception {
  final String message;

  const SolaterraAuthException(this.message);

  @override
  String toString() => message;
}

/// Hasil pendaftaran akun baru.
class AuthSignUpOutcome {
  final AuthAccount? account;
  final bool requiresEmailVerification;
  final String message;

  const AuthSignUpOutcome({
    this.account,
    required this.requiresEmailVerification,
    required this.message,
  });
}

/// Validator formulir autentikasi (Daftar, Login, Lupa Password).
class AuthValidators {
  static final RegExp _usernamePattern = RegExp(r'^[a-zA-Z0-9_]{3,24}$');
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? validateFullName(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Nama lengkap wajib diisi.';
    if (v.length < 2) return 'Nama lengkap minimal 2 karakter.';
    if (v.length > 60) return 'Nama lengkap maksimal 60 karakter.';
    return null;
  }

  static String? validateUsername(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Username wajib diisi.';
    if (!_usernamePattern.hasMatch(v)) {
      return 'Username 3–24 karakter (huruf, angka, atau garis bawah _).';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Email wajib diisi.';
    if (!_emailPattern.hasMatch(v)) return 'Format email tidak valid.';
    return null;
  }

  static String? validatePassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password wajib diisi.';
    if (v.length < 6) return 'Password minimal 6 karakter.';
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    if ((value ?? '').isEmpty) return 'Konfirmasi password wajib diisi.';
    if (value != password) return 'Konfirmasi password tidak cocok.';
    return null;
  }
}

/// Kontrak layanan autentikasi agar dapat terhubung ke Supabase Auth sungguhan
/// sekaligus mudah diuji pada test otomatis tanpa kredensial palsu.
abstract class AuthGateway {
  bool get isConfigured;
  AuthAccount? get currentAccount;
  Stream<AuthAccount?> get authStateChanges;

  Future<bool> isUsernameAvailable(String username);

  Future<AuthSignUpOutcome> signUp({
    required String fullName,
    required String username,
    required String email,
    required String password,
  });

  Future<AuthAccount> signIn({
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<void> sendPasswordReset(String email);
}

/// Implementasi produksi menggunakan **Supabase Auth** (`supabase_flutter`).
class SupabaseAuthGateway implements AuthGateway {
  const SupabaseAuthGateway();

  SupabaseClient _requireClient() {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) {
      throw const SolaterraAuthException(
        'Konfigurasi Supabase (SUPABASE_URL & SUPABASE_ANON_KEY) belum diatur.',
      );
    }
    return client;
  }

  @override
  bool get isConfigured => SupabaseConfig.isInitialized;

  @override
  AuthAccount? get currentAccount {
    final user = SupabaseConfig.clientOrNull?.auth.currentUser;
    if (user == null) return null;
    return _mapUser(user);
  }

  @override
  Stream<AuthAccount?> get authStateChanges {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) {
      return const Stream<AuthAccount?>.empty();
    }
    return client.auth.onAuthStateChange.map((event) {
      final user = event.session?.user;
      return user == null ? null : _mapUser(user);
    });
  }

  AuthAccount _mapUser(User user) {
    final meta = user.userMetadata ?? const <String, dynamic>{};
    return AuthAccount(
      userId: user.id,
      email: user.email ?? '',
      fullName: (meta['full_name'] ?? '').toString().trim(),
      username: (meta['username'] ?? '').toString().trim(),
    );
  }

  @override
  Future<bool> isUsernameAvailable(String username) async {
    final client = _requireClient();
    final clean = username.trim().toLowerCase();
    try {
      final result = await client.rpc(
        'is_username_available',
        params: {'p_username': clean},
      );
      return result == true;
    } catch (_) {
      // Bila RPC belum dijalankan di DB, biarkan constraint unique DB yang menjaga.
      return true;
    }
  }

  @override
  Future<AuthSignUpOutcome> signUp({
    required String fullName,
    required String username,
    required String email,
    required String password,
  }) async {
    final client = _requireClient();
    final cleanName = fullName.trim();
    final cleanUsername = username.trim().toLowerCase();
    final cleanEmail = email.trim().toLowerCase();

    final available = await isUsernameAvailable(cleanUsername);
    if (!available) {
      throw const SolaterraAuthException(
        'Username sudah digunakan. Pilih username unik lainnya.',
      );
    }

    try {
      final response = await client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: {
          'full_name': cleanName,
          'username': cleanUsername,
        },
      );

      final user = response.user;
      if (user == null) {
        throw const SolaterraAuthException(
          'Pendaftaran gagal. Silakan coba lagi.',
        );
      }

      if (response.session != null) {
        try {
          await client.from('user_profiles').upsert({
            'user_id': user.id,
            'full_name': cleanName,
            'username': cleanUsername,
            'email': cleanEmail,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          });
        } catch (_) {
          // Trigger DB handle_new_solaterra_user sudah membuat profil dasar.
        }
        return AuthSignUpOutcome(
          account: AuthAccount(
            userId: user.id,
            email: cleanEmail,
            fullName: cleanName,
            username: cleanUsername,
          ),
          requiresEmailVerification: false,
          message: 'Akun berhasil dibuat! Selamat datang di SOLATERRA.',
        );
      }

      return const AuthSignUpOutcome(
        requiresEmailVerification: true,
        message:
            'Pendaftaran berhasil! Silakan cek email Anda untuk verifikasi sebelum login.',
      );
    } on AuthException catch (e) {
      throw SolaterraAuthException(_friendlyAuthError(e.message));
    }
  }

  @override
  Future<AuthAccount> signIn({
    required String email,
    required String password,
  }) async {
    final client = _requireClient();
    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const SolaterraAuthException('Login gagal. Periksa email dan password Anda.');
      }
      var account = _mapUser(user);
      try {
        final row = await client
            .from('user_profiles')
            .select('full_name, username')
            .eq('user_id', user.id)
            .maybeSingle();
        if (row != null) {
          account = AuthAccount(
            userId: user.id,
            email: user.email ?? email.trim().toLowerCase(),
            fullName: (row['full_name'] ?? account.fullName).toString().trim(),
            username: (row['username'] ?? account.username).toString().trim(),
          );
        }
      } catch (_) {
        // Gunakan metadata user bila query profil belum tersedia.
      }
      return account;
    } on AuthException catch (e) {
      throw SolaterraAuthException(_friendlyAuthError(e.message));
    }
  }

  @override
  Future<void> signOut() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return;
    await client.auth.signOut();
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    final client = _requireClient();
    try {
      await client.auth.resetPasswordForEmail(email.trim().toLowerCase());
    } on AuthException catch (e) {
      throw SolaterraAuthException(_friendlyAuthError(e.message));
    }
  }

  String _friendlyAuthError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Email atau password salah. Silakan periksa kembali.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email belum diverifikasi. Silakan buka tautan verifikasi di kotak masuk Anda.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already exists')) {
      return 'Email sudah terdaftar. Silakan masuk atau gunakan fitur Lupa Password.';
    }
    if (lower.contains('username') && lower.contains('unique')) {
      return 'Username sudah digunakan. Pilih username unik lainnya.';
    }
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
    }
    return raw;
  }
}
