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

  static const String photoBucketName = 'solaterra-photos';

  static bool _initialized = false;

  static bool get isConfigured {
    final trimmedUrl = url.trim();
    final trimmedKey = anonKey.trim();
    final uri = Uri.tryParse(trimmedUrl);
    return trimmedUrl.isNotEmpty &&
        trimmedKey.isNotEmpty &&
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty &&
        !trimmedUrl.contains('YOUR_PROJECT_REF');
  }

  static bool get isInitialized => _initialized;

  static Future<bool> initializeIfConfigured() async {
    if (_initialized) return true;
    if (!isConfigured) return false;
    await Supabase.initialize(
      url: url.trim(),
      publishableKey: anonKey.trim(),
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
