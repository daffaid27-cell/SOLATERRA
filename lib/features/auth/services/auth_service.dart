import 'dart:async';

import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/auth/services/supabase_config.dart';

/// Kategori kegagalan autentikasi agar error jaringan, konfigurasi,
/// dan error autentikasi Supabase dapat dibedakan dengan jelas.
enum SolaterraAuthErrorType {
  authentication,
  network,
  configuration,
  validation,
  unknown,
}

/// Exception terkontrol untuk proses autentikasi SOLATERRA.
class SolaterraAuthException implements Exception {
  final String message;
  final SolaterraAuthErrorType type;

  const SolaterraAuthException(
    this.message, {
    this.type = SolaterraAuthErrorType.authentication,
  });

  bool get isNetworkError => type == SolaterraAuthErrorType.network;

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
  static final RegExp _usernameAllowedPattern = RegExp(r'^[a-zA-Z0-9_ ]+$');
  static final RegExp _hasLetterPattern = RegExp(r'[a-zA-Z]');
  static final RegExp _multiWhitespacePattern = RegExp(r'\s+');
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Normalisasi username: pangkas spasi ujung, rapikan spasi ganda, huruf kecil.
  static String normalizeUsername(String value) =>
      value.trim().replaceAll(_multiWhitespacePattern, ' ').toLowerCase();

  static String? validateFullName(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Nama lengkap wajib diisi.';
    if (v.length < 2) return 'Nama lengkap minimal 2 karakter.';
    if (v.length > 60) return 'Nama lengkap maksimal 60 karakter.';
    return null;
  }

  static String? validateUsername(String? value) {
    final v = (value ?? '').trim().replaceAll(_multiWhitespacePattern, ' ');
    if (v.isEmpty) return 'Username wajib diisi.';
    if (v.length < 3 || v.length > 24) {
      return 'Username harus terdiri dari 3–24 karakter.';
    }
    if (!_usernameAllowedPattern.hasMatch(v) || !_hasLetterPattern.hasMatch(v)) {
      return 'Username boleh berisi huruf dan spasi (angka atau _ opsional, tanpa simbol).';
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
    final clean = AuthValidators.normalizeUsername(username);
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
    final cleanUsername = AuthValidators.normalizeUsername(username);
    final cleanEmail = email.trim().toLowerCase();

    final available = await isUsernameAvailable(cleanUsername);
    if (!available) {
      throw const SolaterraAuthException(
        'Username sudah digunakan. Pilih username unik lainnya.',
        type: SolaterraAuthErrorType.validation,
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
    } on SolaterraAuthException {
      rethrow;
    } catch (e) {
      throw AuthErrorClassifier.classify(e);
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
        throw const SolaterraAuthException(
          'Login gagal. Periksa email dan password Anda.',
        );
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
    } on SolaterraAuthException {
      rethrow;
    } catch (e) {
      throw AuthErrorClassifier.classify(e);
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
    } on SolaterraAuthException {
      rethrow;
    } catch (e) {
      throw AuthErrorClassifier.classify(e);
    }
  }
}

/// Klasifikasi error jaringan vs error autentikasi Supabase agar pesan ke
/// pengguna jelas dan tidak menampilkan pesan teknis mentah seperti
/// `ClientException: Failed to fetch`.
class AuthErrorClassifier {
  static SolaterraAuthException classify(Object error) {
    if (error is SolaterraAuthException) return error;

    if (error is AuthRetryableFetchException) {
      final statusCode = int.tryParse(error.statusCode ?? '');
      if (statusCode != null && statusCode >= 500) {
        return SolaterraAuthException(
          'Server autentikasi Supabase sedang mengalami gangguan (HTTP $statusCode). Coba lagi beberapa saat.',
          type: SolaterraAuthErrorType.network,
        );
      }
      return const SolaterraAuthException(
        'Gagal terhubung ke server autentikasi Supabase (koneksi/jaringan terputus). Periksa koneksi internet Anda, pastikan proyek Supabase aktif, dan periksa konfigurasi SUPABASE_URL pada build ini.',
        type: SolaterraAuthErrorType.network,
      );
    }

    if (error is ClientException || error is TimeoutException) {
      return const SolaterraAuthException(
        'Gagal terhubung ke server autentikasi Supabase (koneksi/jaringan terputus). Periksa koneksi internet Anda, pastikan proyek Supabase aktif, dan periksa konfigurasi SUPABASE_URL pada build ini.',
        type: SolaterraAuthErrorType.network,
      );
    }

    if (error is AuthException) {
      return _classifyAuthException(error);
    }

    final lower = error.toString().toLowerCase();
    if (_looksLikeNetworkError(lower)) {
      return const SolaterraAuthException(
        'Gagal terhubung ke server autentikasi Supabase (koneksi/jaringan terputus). Periksa koneksi internet Anda, pastikan proyek Supabase aktif, dan periksa konfigurasi SUPABASE_URL pada build ini.',
        type: SolaterraAuthErrorType.network,
      );
    }

    return const SolaterraAuthException(
      'Terjadi kesalahan saat memproses autentikasi. Silakan coba lagi.',
      type: SolaterraAuthErrorType.unknown,
    );
  }

  static SolaterraAuthException _classifyAuthException(AuthException e) {
    final raw = e.message.trim();
    final lower = raw.toLowerCase();

    if (_looksLikeNetworkError(lower)) {
      return const SolaterraAuthException(
        'Gagal terhubung ke server autentikasi Supabase (koneksi/jaringan terputus). Periksa koneksi internet Anda, pastikan proyek Supabase aktif, dan periksa konfigurasi SUPABASE_URL pada build ini.',
        type: SolaterraAuthErrorType.network,
      );
    }
    if (lower.contains('invalid api key') ||
        lower.contains('no api key found') ||
        lower.contains('apikey')) {
      return const SolaterraAuthException(
        'Konfigurasi kunci API Supabase tidak valid. Periksa SUPABASE_ANON_KEY pada build ini.',
        type: SolaterraAuthErrorType.configuration,
      );
    }
    if (lower.contains('invalid login credentials')) {
      return const SolaterraAuthException(
        'Email atau password salah. Silakan periksa kembali.',
      );
    }
    if (lower.contains('email not confirmed')) {
      return const SolaterraAuthException(
        'Email belum diverifikasi. Silakan buka tautan verifikasi di kotak masuk Anda.',
      );
    }
    if (lower.contains('user already registered') ||
        lower.contains('already exists')) {
      return const SolaterraAuthException(
        'Email sudah terdaftar. Silakan masuk atau gunakan fitur Lupa Password.',
      );
    }
    if (lower.contains('signup is disabled') ||
        lower.contains('signups not allowed')) {
      return const SolaterraAuthException(
        'Pendaftaran akun baru sedang dinonaktifkan pada pengaturan Supabase Auth.',
        type: SolaterraAuthErrorType.configuration,
      );
    }
    if (lower.contains('unable to validate email') ||
        (lower.contains('email') && lower.contains('invalid'))) {
      return const SolaterraAuthException(
        'Format email tidak diterima oleh server autentikasi. Periksa kembali alamat email Anda.',
        type: SolaterraAuthErrorType.validation,
      );
    }
    if (lower.contains('weak_password') ||
        lower.contains('password should be at least')) {
      return const SolaterraAuthException(
        'Password terlalu lemah. Gunakan minimal 6 karakter.',
        type: SolaterraAuthErrorType.validation,
      );
    }
    if (lower.contains('username') && lower.contains('unique')) {
      return const SolaterraAuthException(
        'Username sudah digunakan. Pilih username unik lainnya.',
        type: SolaterraAuthErrorType.validation,
      );
    }
    if (lower.contains('database error saving new user')) {
      return const SolaterraAuthException(
        'Gagal menyimpan profil akun baru di database Supabase. Pastikan skema database terbaru sudah diterapkan.',
        type: SolaterraAuthErrorType.configuration,
      );
    }
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return const SolaterraAuthException(
        'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.',
      );
    }
    return SolaterraAuthException(
      raw.isEmpty ? 'Autentikasi gagal. Silakan coba lagi.' : raw,
    );
  }

  static bool _looksLikeNetworkError(String lower) {
    return lower.contains('failed to fetch') ||
        lower.contains('clientexception') ||
        lower.contains('socketexception') ||
        lower.contains('xmlhttprequest') ||
        lower.contains('networkerror') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection refused') ||
        lower.contains('connection reset') ||
        lower.contains('handshakeexception') ||
        lower.contains('timed out');
  }
}
