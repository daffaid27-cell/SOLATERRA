/// Konfigurasi endpoint backend AI SOLASOIL (`POST /soil-analyze`).
///
/// Tidak pernah menyimpan API key di sisi Flutter.
class SoilAiConfig {
  static const int maxImageBytes = 4 * 1024 * 1024;
  static const Duration requestTimeout = Duration(seconds: 50);

  static String get endpointUrl {
    const direct = String.fromEnvironment(
      'SOLASOIL_AI_ENDPOINT',
      defaultValue: '',
    );
    if (direct.trim().isNotEmpty) return direct.trim();

    const base = String.fromEnvironment(
      'SOLATERRA_AI_BASE_URL',
      defaultValue: '',
    );
    if (base.trim().isNotEmpty) {
      return _joinBasePath(base.trim(), '/soil-analyze');
    }

    const care = String.fromEnvironment(
      'SOLACARE_AI_ENDPOINT',
      defaultValue: '',
    );
    if (care.trim().isNotEmpty) {
      return _deriveFromEndpoint(care.trim(), '/analyze', '/soil-analyze');
    }

    const space = String.fromEnvironment(
      'SOLASPACE_AI_ENDPOINT',
      defaultValue: '',
    );
    if (space.trim().isNotEmpty) {
      return _deriveFromEndpoint(
        space.trim(),
        '/garden-analyze',
        '/soil-analyze',
      );
    }

    return '';
  }

  static String _joinBasePath(String baseUrl, String path) {
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return '$cleanBase$path';
  }

  static String _deriveFromEndpoint(
    String existingEndpoint,
    String suffixToReplace,
    String targetPath,
  ) {
    final trimmed = existingEndpoint.endsWith('/')
        ? existingEndpoint.substring(0, existingEndpoint.length - 1)
        : existingEndpoint;
    if (trimmed.endsWith(suffixToReplace)) {
      return '${trimmed.substring(0, trimmed.length - suffixToReplace.length)}$targetPath';
    }
    return '';
  }
}
