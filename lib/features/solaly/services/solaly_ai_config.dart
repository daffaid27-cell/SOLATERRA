/// Konfigurasi endpoint backend proxy untuk layanan SOLALY (`/solaly-chat`).
///
/// Seluruh permintaan diarahkan ke Cloudflare Worker agar API key Gemini
/// tidak pernah ditanam atau disimpan di dalam aplikasi Flutter.
class SolalyAiConfig {
  SolalyAiConfig._();

  static const String _explicitEndpoint = String.fromEnvironment(
    'SOLALY_AI_ENDPOINT',
    defaultValue: '',
  );

  static const String _sharedBaseUrl = String.fromEnvironment(
    'SOLATERRA_AI_BASE_URL',
    defaultValue: '',
  );

  static const String _solacareEndpointFallback = String.fromEnvironment(
    'SOLACARE_AI_ENDPOINT',
    defaultValue: '',
  );

  static const String _solaspaceEndpointFallback = String.fromEnvironment(
    'SOLASPACE_AI_ENDPOINT',
    defaultValue: '',
  );

  static const int maxMessageChars = 1500;
  static const int maxHistoryItems = 10;
  static const Duration requestTimeout = Duration(seconds: 30);

  /// URL endpoint `/solaly-chat` dengan prioritas:
  /// 1. `--dart-define=SOLALY_AI_ENDPOINT=https://.../solaly-chat`
  /// 2. `--dart-define=SOLATERRA_AI_BASE_URL=https://...` (+ `/solaly-chat`)
  /// 3. Derivasi dari `--dart-define=SOLACARE_AI_ENDPOINT` (`/analyze` -> `/solaly-chat`)
  /// 4. Derivasi dari `--dart-define=SOLASPACE_AI_ENDPOINT` (`/garden-analyze` -> `/solaly-chat`)
  static String get endpointUrl => resolveEndpointUrl(
        explicitEndpoint: _explicitEndpoint,
        sharedBaseUrl: _sharedBaseUrl,
        solacareEndpoint: _solacareEndpointFallback,
        solaspaceEndpoint: _solaspaceEndpointFallback,
      );

  static String resolveEndpointUrl({
    required String explicitEndpoint,
    String sharedBaseUrl = '',
    String solacareEndpoint = '',
    String solaspaceEndpoint = '',
  }) {
    final direct = explicitEndpoint.trim();
    if (direct.isNotEmpty) return direct;

    final base = sharedBaseUrl.trim();
    if (base.isNotEmpty) {
      final normalizedBase =
          base.endsWith('/') ? base.substring(0, base.length - 1) : base;
      return '$normalizedBase/solaly-chat';
    }

    return _deriveFromSuffix(solacareEndpoint, '/analyze') ??
        _deriveFromSuffix(solaspaceEndpoint, '/garden-analyze') ??
        '';
  }

  static String? _deriveFromSuffix(String raw, String suffix) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    final path = uri.path.endsWith('/') && uri.path.length > 1
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;
    if (!path.endsWith(suffix)) return null;
    final prefix = path.substring(0, path.length - suffix.length);
    return uri.replace(path: '$prefix/solaly-chat').toString();
  }
}
