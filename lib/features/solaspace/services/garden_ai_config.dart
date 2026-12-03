/// Konfigurasi layanan AI Vision untuk AI Smart Garden Planner (SOLASPACE).
///
/// Seluruh permintaan diarahkan ke backend Cloudflare Worker (`/garden-analyze`)
/// agar API key tidak pernah disimpan di dalam aplikasi Flutter.
class GardenAiConfig {
  GardenAiConfig._();

  static const String _explicitEndpoint = String.fromEnvironment(
    'SOLASPACE_AI_ENDPOINT',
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

  static const String _explicitVisualizeEndpoint = String.fromEnvironment(
    'SOLASPACE_VISUALIZE_ENDPOINT',
    defaultValue: '',
  );

  /// URL endpoint `/garden-analyze` yang diselesaikan dengan prioritas:
  /// 1. `--dart-define=SOLASPACE_AI_ENDPOINT=https://.../garden-analyze`
  /// 2. `--dart-define=SOLATERRA_AI_BASE_URL=https://...` (+ `/garden-analyze`)
  /// 3. Derivasi otomatis dari `--dart-define=SOLACARE_AI_ENDPOINT` bila berakhiran `/analyze`
  static String get endpointUrl => resolveEndpointUrl(
        explicitEndpoint: _explicitEndpoint,
        sharedBaseUrl: _sharedBaseUrl,
        solacareEndpoint: _solacareEndpointFallback,
      );

  /// URL endpoint `/garden-visualize` untuk AI Garden Visualization Before–After.
  ///
  /// Prioritas resolusi:
  /// 1. `--dart-define=SOLASPACE_VISUALIZE_ENDPOINT=https://.../garden-visualize`
  /// 2. `--dart-define=SOLATERRA_AI_BASE_URL=https://...` (+ `/garden-visualize`)
  /// 3. Derivasi dari `SOLASPACE_AI_ENDPOINT` (`/garden-analyze` -> `/garden-visualize`)
  /// 4. Derivasi dari `SOLACARE_AI_ENDPOINT` (`/analyze` -> `/garden-visualize`)
  static String get visualizeEndpointUrl => resolveVisualizeEndpointUrl(
        explicitVisualizeEndpoint: _explicitVisualizeEndpoint,
        sharedBaseUrl: _sharedBaseUrl,
        gardenAnalyzeEndpoint: _explicitEndpoint,
        solacareEndpoint: _solacareEndpointFallback,
      );

  static String resolveVisualizeEndpointUrl({
    required String explicitVisualizeEndpoint,
    String sharedBaseUrl = '',
    String gardenAnalyzeEndpoint = '',
    String solacareEndpoint = '',
  }) {
    final direct = explicitVisualizeEndpoint.trim();
    if (direct.isNotEmpty) return direct;

    final base = sharedBaseUrl.trim();
    if (base.isNotEmpty) {
      final normalizedBase =
          base.endsWith('/') ? base.substring(0, base.length - 1) : base;
      return '$normalizedBase/garden-visualize';
    }

    String? deriveFrom(String raw, String suffix) {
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
      return uri.replace(path: '$prefix/garden-visualize').toString();
    }

    return deriveFrom(gardenAnalyzeEndpoint, '/garden-analyze') ??
        deriveFrom(solacareEndpoint, '/analyze') ??
        '';
  }

  /// Resolver deterministik (mudah diuji di unit test).
  static String resolveEndpointUrl({
    required String explicitEndpoint,
    String sharedBaseUrl = '',
    String solacareEndpoint = '',
  }) {
    final direct = explicitEndpoint.trim();
    if (direct.isNotEmpty) return direct;

    final base = sharedBaseUrl.trim();
    if (base.isNotEmpty) {
      final normalizedBase =
          base.endsWith('/') ? base.substring(0, base.length - 1) : base;
      return '$normalizedBase/garden-analyze';
    }

    final care = solacareEndpoint.trim();
    if (care.isNotEmpty) {
      final uri = Uri.tryParse(care);
      if (uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.host.isNotEmpty) {
        final normalizedPath = uri.path.endsWith('/') && uri.path.length > 1
            ? uri.path.substring(0, uri.path.length - 1)
            : uri.path;
        if (normalizedPath.endsWith('/analyze')) {
          final prefix = normalizedPath.substring(
            0,
            normalizedPath.length - '/analyze'.length,
          );
          return uri.replace(path: '$prefix/garden-analyze').toString();
        }
      }
    }

    return '';
  }

  /// Batas ukuran maksimal file foto sebelum di-encode ke Base64 (4 MB).
  static const int maxImageBytes = 4 * 1024 * 1024;

  /// Batas waktu tunggu permintaan HTTP ke backend AI (lebih lama dari
  /// batas total 40 detik Worker agar proses primary + fallback selesai tuntas).
  static const Duration requestTimeout = Duration(seconds: 65);

  /// Batas waktu tunggu permintaan visualisasi gambar ke backend AI
  /// (lebih lama dari batas 50 detik Worker image generation).
  static const Duration visualizeRequestTimeout = Duration(seconds: 65);
}
