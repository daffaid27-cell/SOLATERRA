/// Konfigurasi layanan AI Vision untuk fitur SOLASEED (`/seed-analyze`).
///
/// Seluruh permintaan diarahkan ke backend Cloudflare Worker agar API key
/// tidak pernah disimpan di dalam aplikasi Flutter.
class SeedAiConfig {
  SeedAiConfig._();

  static const String _explicitEndpoint = String.fromEnvironment(
    'SOLASEED_AI_ENDPOINT',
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

  static const int maxImageBytes = 4 * 1024 * 1024;
  static const Duration requestTimeout = Duration(seconds: 50);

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
      return '$normalizedBase/seed-analyze';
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
    return uri.replace(path: '$prefix/seed-analyze').toString();
  }
}
