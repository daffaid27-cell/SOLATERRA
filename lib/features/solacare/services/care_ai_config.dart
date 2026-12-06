/// Konfigurasi layanan AI Vision untuk fitur SOLACARE.
///
/// Endpoint diarahkan ke backend proxy agar API key tidak ditanam di aplikasi.
/// Pemilihan model AI ditentukan sepenuhnya di sisi backend.
class CareAiConfig {
  CareAiConfig._();

  /// URL endpoint proxy backend yang dapat diisi saat build/run melalui
  /// `--dart-define=SOLACARE_AI_ENDPOINT=https://...`.
  static const String _explicitEndpoint = String.fromEnvironment(
    'SOLACARE_AI_ENDPOINT',
    defaultValue: '',
  );

  static const String _sharedBaseUrl = String.fromEnvironment(
    'SOLATERRA_AI_BASE_URL',
    defaultValue: '',
  );

  static String get endpointUrl => resolveEndpointUrl(
        explicitEndpoint: _explicitEndpoint,
        sharedBaseUrl: _sharedBaseUrl,
      );

  static String resolveEndpointUrl({
    required String explicitEndpoint,
    String sharedBaseUrl = '',
  }) {
    final direct = explicitEndpoint.trim();
    if (direct.isNotEmpty) return direct;
    final base = sharedBaseUrl.trim();
    if (base.isEmpty) return '';
    final normalizedBase =
        base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    return '$normalizedBase/analyze';
  }

  /// Batas ukuran maksimal file foto sebelum di-encode ke Base64 (4 MB).
  static const int maxImageBytes = 4 * 1024 * 1024;

  /// Batas waktu tunggu permintaan HTTP ke backend AI (lebih lama dari
  /// batas 45 detik Worker agar proses utama + fallback selesai tuntas).
  static const Duration requestTimeout = Duration(seconds: 50);
}
