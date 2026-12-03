/// Helper pemformat angka, mata uang Rupiah, berat, luas, dan persentase
/// khusus lapisan presentasi UI SOLASPACE.
///
/// Prinsip integritas:
/// - Hanya digunakan untuk tampilan teks pada antarmuka pengguna.
/// - Tidak pernah mengubah nilai asli pada model atau layanan domain.
/// - Tidak boleh digunakan untuk perhitungan agronomi maupun ekonomi.
class SpaceUiFormatters {
  SpaceUiFormatters._();

  /// Teks standar bila nilai numerik bernilai `null`, `NaN`, atau tak hingga.
  static const String defaultPlaceholder = '—';

  /// Memformat bilangan bulat dengan pemisah ribuan titik khas Indonesia.
  ///
  /// Pembulatan dilakukan hanya pada string keluaran presentasi.
  static String formatInteger(
    num? value, {
    String placeholder = defaultPlaceholder,
  }) {
    if (!_isValidFiniteNumber(value)) return placeholder;
    final rounded = value!.toDouble().round();
    if (rounded == 0) return '0';
    final isNegative = rounded < 0;
    final digits = _insertThousandsSeparator(rounded.abs().toString());
    return isNegative ? '-$digits' : digits;
  }

  /// Memformat angka desimal dengan pemisah ribuan `.` dan koma desimal `,`.
  ///
  /// - [decimals] menentukan jumlah digit di belakang koma (minimum 0).
  /// - Jika [trimTrailingZeros] bernilai `true`, angka nol di akhir pecahan
  ///   dihilangkan agar ringkas (mis. `12,50` → `12,5`, `12,00` → `12`).
  static String formatDecimal(
    num? value, {
    int decimals = 2,
    bool trimTrailingZeros = true,
    String placeholder = defaultPlaceholder,
  }) {
    if (!_isValidFiniteNumber(value)) return placeholder;
    final safeDecimals = decimals < 0 ? 0 : decimals;
    final numeric = value!.toDouble();
    final isNegative = numeric < 0;
    final fixed = numeric.abs().toStringAsFixed(safeDecimals);

    final parts = fixed.split('.');
    final intPart = parts[0];
    var fracPart = parts.length > 1 ? parts[1] : '';

    if (trimTrailingZeros && fracPart.isNotEmpty) {
      fracPart = fracPart.replaceFirst(RegExp(r'0+$'), '');
    }

    final isZeroFormatted =
        intPart == '0' && (fracPart.isEmpty || RegExp(r'^0+$').hasMatch(fracPart));

    final formattedInt = _insertThousandsSeparator(intPart);
    final combined =
        fracPart.isEmpty ? formattedInt : '$formattedInt,$fracPart';

    if (isZeroFormatted) return combined;
    return isNegative ? '-$combined' : combined;
  }

  /// Memformat nominal mata uang Rupiah dengan standar Indonesia (`Rp1.250.000`).
  ///
  /// - Nilai negatif ditampilkan sebagai `-Rp250.000`.
  /// - Nilai nol ditampilkan sebagai `Rp0`.
  /// - Secara default [decimals] adalah `0` untuk tampilan Rupiah ringkas,
  ///   tanpa pernah membulatkan nilai asli pada model domain.
  static String formatRupiah(
    num? value, {
    int decimals = 0,
    bool includeSymbol = true,
    bool trimTrailingZeros = false,
    String placeholder = defaultPlaceholder,
  }) {
    if (!_isValidFiniteNumber(value)) return placeholder;
    final safeDecimals = decimals < 0 ? 0 : decimals;
    final numeric = value!.toDouble();
    final formattedAbs = formatDecimal(
      numeric.abs(),
      decimals: safeDecimals,
      trimTrailingZeros: trimTrailingZeros,
      placeholder: placeholder,
    );

    final isZero =
        formattedAbs == '0' || RegExp(r'^0,0+$').hasMatch(formattedAbs);
    final sign = (numeric < 0 && !isZero) ? '-' : '';
    final symbol = includeSymbol ? 'Rp' : '';
    return '$sign$symbol$formattedAbs';
  }

  /// Memformat berat dalam satuan gram (`g`).
  static String formatGrams(
    num? grams, {
    int decimals = 1,
    bool trimTrailingZeros = true,
    String placeholder = defaultPlaceholder,
  }) {
    if (!_isValidFiniteNumber(grams)) return placeholder;
    final formatted = formatDecimal(
      grams,
      decimals: decimals,
      trimTrailingZeros: trimTrailingZeros,
      placeholder: placeholder,
    );
    return '$formatted g';
  }

  /// Memformat berat dalam satuan kilogram (`kg`).
  static String formatKilograms(
    num? kilograms, {
    int decimals = 2,
    bool trimTrailingZeros = true,
    String placeholder = defaultPlaceholder,
  }) {
    if (!_isValidFiniteNumber(kilograms)) return placeholder;
    final formatted = formatDecimal(
      kilograms,
      decimals: decimals,
      trimTrailingZeros: trimTrailingZeros,
      placeholder: placeholder,
    );
    return '$formatted kg';
  }

  /// Memformat berat yang sumber domainnya dalam gram (`g`) menjadi `g` atau
  /// `kg` khusus untuk tampilan UI tanpa mengubah nilai sumber.
  static String formatWeightFromGrams(
    num? grams, {
    int gramDecimals = 1,
    int kgDecimals = 2,
    bool autoConvertToKg = true,
    bool trimTrailingZeros = true,
    String placeholder = defaultPlaceholder,
  }) {
    if (!_isValidFiniteNumber(grams)) return placeholder;
    final numeric = grams!.toDouble();
    if (autoConvertToKg && numeric.abs() >= 1000.0) {
      return formatKilograms(
        numeric / 1000.0,
        decimals: kgDecimals,
        trimTrailingZeros: trimTrailingZeros,
        placeholder: placeholder,
      );
    }
    return formatGrams(
      numeric,
      decimals: gramDecimals,
      trimTrailingZeros: trimTrailingZeros,
      placeholder: placeholder,
    );
  }

  /// Memformat luas bidang lahan dalam satuan meter persegi (`m²`).
  static String formatAreaSqm(
    num? squareMeters, {
    int decimals = 2,
    bool trimTrailingZeros = true,
    String placeholder = defaultPlaceholder,
  }) {
    if (!_isValidFiniteNumber(squareMeters)) return placeholder;
    final formatted = formatDecimal(
      squareMeters,
      decimals: decimals,
      trimTrailingZeros: trimTrailingZeros,
      placeholder: placeholder,
    );
    return '$formatted m²';
  }

  /// Memformat persentase dengan tanda `%` (mis. `90%`, `12,5%`).
  static String formatPercent(
    num? percent, {
    int decimals = 1,
    bool trimTrailingZeros = true,
    String placeholder = defaultPlaceholder,
  }) {
    if (!_isValidFiniteNumber(percent)) return placeholder;
    final formatted = formatDecimal(
      percent,
      decimals: decimals,
      trimTrailingZeros: trimTrailingZeros,
      placeholder: placeholder,
    );
    return '$formatted%';
  }

  static bool _isValidFiniteNumber(num? value) {
    if (value == null) return false;
    final numeric = value.toDouble();
    return numeric.isFinite;
  }

  static String _insertThousandsSeparator(String digits) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    final remainder = digits.length % 3;
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (i - remainder) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
