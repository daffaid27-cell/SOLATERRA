import 'package:supabase_flutter/supabase_flutter.dart';

/// Konfigurasi aman Supabase untuk SOLATERRA (hanya menggunakan URL & Anon Key).
///
/// Tidak pernah menaruh service_role key atau kredensial palsu di kode Flutter.
/// Nilai diisi melalui `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`.
class SupabaseConfig {
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// Mode Preview UI lokal (hanya aktif jika `--dart-define=SOLATERRA_UI_PREVIEW=true`).
  /// Tidak pernah aktif secara default dan tidak pernah mengakses database produksi.
  static const bool uiPreviewEnabled = bool.fromEnvironment(
    'SOLATERRA_UI_PREVIEW',
    defaultValue: false,
  );

  static const String photoBucketName = 'solaterra-photos';

  static bool _initialized = false;

  /// Membersihkan nilai environment dari spasi/baris baru, tanda kutip berlebih,
  /// dan trailing slash agar endpoint `/auth/v1/signup` tidak rusak oleh `//`.
  static String sanitizeUrl(String raw) {
    var value = raw.trim();
    if ((value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))) {
      if (value.length >= 2) {
        value = value.substring(1, value.length - 1).trim();
      }
    }
    return value.replaceFirst(RegExp(r'/+$'), '');
  }

  /// Membersihkan anon/publishable key dari spasi/baris baru dan tanda kutip
  /// berlebih yang dapat menyebabkan browser `fetch()` menolak header `apikey`.
  static String sanitizeKey(String raw) {
    var value = raw.trim();
    if ((value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))) {
      if (value.length >= 2) {
        value = value.substring(1, value.length - 1).trim();
      }
    }
    return value;
  }

  static String get normalizedUrl => sanitizeUrl(url);

  static String get normalizedAnonKey => sanitizeKey(anonKey);

  static bool isValidUrl(String raw) {
    final cleaned = sanitizeUrl(raw);
    if (cleaned.isEmpty || RegExp(r'\s').hasMatch(cleaned)) return false;
    if (cleaned.contains('YOUR_PROJECT_REF')) return false;
    final uri = Uri.tryParse(cleaned);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  static bool isValidAnonKey(String raw) {
    final cleaned = sanitizeKey(raw);
    if (cleaned.isEmpty || RegExp(r'[\r\n\s]').hasMatch(cleaned)) return false;
    if (cleaned.contains('YOUR_SUPABASE_ANON_KEY')) return false;
    return true;
  }

  /// Mendeteksi format key `sb_publishable_...` (baru) vs Legacy JWT (`eyJ...`).
  static bool isNewPublishableKey(String raw) =>
      sanitizeKey(raw).startsWith('sb_publishable_');

  static bool isLegacyJwtAnonKey(String raw) {
    final cleaned = sanitizeKey(raw);
    return cleaned.startsWith('eyJ') && cleaned.split('.').length == 3;
  }

  static bool get isConfigured =>
      isValidUrl(url) && isValidAnonKey(anonKey);

  static bool get isInitialized => _initialized;

  static Future<bool> initializeIfConfigured() async {
    if (_initialized) return true;
    if (!isConfigured) return false;
    await Supabase.initialize(
      url: normalizedUrl,
      publishableKey: normalizedAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    _initialized = true;
    return true;
  }

  static SupabaseClient? get clientOrNull =>
      _initialized ? Supabase.instance.client : null;
}
