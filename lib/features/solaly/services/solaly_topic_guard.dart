import 'package:solaterra/features/solaly/models/solaly_message.dart';

/// Penjaga cakupan topik SOLALY agar hanya menjawab pertanyaan seputar
/// ekosistem SOLATERRA dan pertanian/budidaya tanaman.
class SolalyTopicGuard {
  static const String outOfScopeRefusal =
      'Maaf, saya SOLALY, asisten pertanian SOLATERRA. Saya hanya dapat membantu pertanyaan seputar budidaya, tanaman, dan fitur SOLATERRA. Ada yang ingin Anda tanyakan tentang pertanian?';

  static const List<String> _explicitOutOfScopeKeywords = [
    'resep masakan',
    'cara memasak',
    'cara masak',
    'masak nasi',
    'resep sambal',
    'resep goreng',
    'resep kue',
    'kuliner',
    'politik',
    'pemilu',
    'presiden',
    'partai',
    'dpr',
    'kampanye',
    'hiburan',
    'film terbaik',
    'nonton film',
    'lagu',
    'musik',
    'konser',
    'artis',
    'selebriti',
    'gosip',
    'anime',
    'drama korea',
    'sepak bola',
    'liga inggris',
    'piala dunia',
    'nba',
    'matematika',
    'aljabar',
    'integral',
    'turunan',
    'persamaan kuadrat',
    'rumus fisika',
    'coding',
    'pemrograman',
    'python',
    'javascript',
    'bitcoin',
    'saham',
    'kripto',
    'crypto',
    'zodiak',
    'ramalan bintang',
  ];

  static const List<String> _inScopeKeywords = [
    // Modul & aplikasi SOLATERRA
    'solaterra',
    'solaly',
    'solaspace',
    'solaseed',
    'solacare',
    'solasoil',
    'solaclimate',
    'solagrow',
    'solaharvest',
    'solainsight',
    'solafarm',
    'sola farm',
    'ai garden',
    'smart space',
    'ruang tanam',
    'rak bertingkat',
    'vertikal',
    'rencana tanam',
    'kapasitas',
    'aplikasi',
    'fitur',
    'modul',
    'profil',
    'katalog',
    // 7 komoditas utama & famili
    'cabai',
    'cabe',
    'rawit',
    'tomat',
    'determinate',
    'indeterminate',
    'terong',
    'terung',
    'kentang',
    'paprika',
    'solanaceae',
    // Istilah pertanian & budidaya umum
    'tani',
    'pertanian',
    'petani',
    'budidaya',
    'tanam',
    'tanaman',
    'berkebun',
    'kebun',
    'lahan',
    'pekarangan',
    'pot',
    'polybag',
    'polibag',
    'bedengan',
    'mulsa',
    'jarak tanam',
    'benih',
    'bibit',
    'semai',
    'kecambah',
    'perkecambahan',
    'tanah',
    'media tanam',
    'ph',
    'kompos',
    'pupuk',
    'pemupukan',
    'npk',
    'urea',
    'organik',
    'nutrisi',
    'siram',
    'penyiraman',
    'irigasi',
    'drainase',
    'hama',
    'penyakit',
    'jamur',
    'bakteri',
    'virus',
    'kutu',
    'ulat',
    'thrips',
    'tungau',
    'antraknosa',
    'patek',
    'layu',
    'bercak',
    'keriting',
    'busuk',
    'fungisida',
    'insektisida',
    'pestisida',
    'gulma',
    'daun',
    'batang',
    'akar',
    'bunga',
    'buah',
    'umbi',
    'tajuk',
    'tinggi',
    'pertumbuhan',
    'vegetatif',
    'generatif',
    'panen',
    'hasil panen',
    'cuaca',
    'iklim',
    'hujan',
    'suhu',
    'kelembapan',
    'kelembaban',
    'angin',
    'kemarau',
    'musim',
    'sinar matahari',
    'greenhouse',
    'hidroponik',
    'kuis',
    'edukasi',
    'misi',
    'water point',
  ];

  static const List<String> _greetingKeywords = [
    'halo',
    'hallo',
    'hai',
    'hi',
    'hello',
    'selamat pagi',
    'selamat siang',
    'selamat sore',
    'selamat malam',
    'assalamualaikum',
    'terima kasih',
    'makasih',
    'thanks',
    'siapa kamu',
    'kamu siapa',
    'bisa bantu apa',
  ];

  static const List<String> _followUpCues = [
    'kenapa',
    'mengapa',
    'bagaimana caranya',
    'gimana caranya',
    'berapa dosis',
    'berapa kali',
    'kapan waktu',
    'lalu bagaimana',
    'langkah selanjutnya',
    'penjelasannya',
    'maksudnya',
    'lebih detail',
    'contohnya',
    'terus',
  ];

  static final RegExp _pureMathExpression = RegExp(
    r'^(berapa\s+)?(\d+\s*[\+\-\*\/x\^]\s*\d+(\s*[\+\-\*\/x\^]\s*\d+)*)\s*\??$',
  );

  /// Menentukan apakah pesan pengguna berada dalam cakupan SOLATERRA & pertanian.
  static bool isInScope(
    String message, {
    List<SolalyMessage> recentHistory = const [],
  }) {
    final normalized = message.trim().toLowerCase();
    if (normalized.isEmpty) return true;

    // 1. Cek soal matematika murni (misal "2 + 2" atau "berapa 15 * 8?")
    if (_pureMathExpression.hasMatch(normalized)) {
      return false;
    }

    // 2. Cek apakah mengandung kata kunci topik terlarang yang jelas di luar pertanian
    final hasExplicitOutOfScope = _explicitOutOfScopeKeywords.any(
      normalized.contains,
    );
    final hasInScope = _inScopeKeywords.any(normalized.contains);

    if (hasExplicitOutOfScope) {
      // Contoh: "resep sambal cabai" menyebut "cabai", tetap di luar budidaya pertanian!
      final isExplicitlyCulinary =
          normalized.contains('resep') ||
          normalized.contains('masak') ||
          normalized.contains('goreng') ||
          normalized.contains('kuliner');
      if (isExplicitlyCulinary) return false;
      if (!hasInScope) return false;
    }

    // 3. Jika langsung menyebut topik pertanian / modul SOLATERRA -> izinkan
    if (hasInScope) return true;

    // 4. Sapaan singkat -> izinkan agar ramah
    if (normalized.length <= 40 && _greetingKeywords.any(normalized.contains)) {
      return true;
    }

    // 5. Pertanyaan lanjutan pendek jika riwayat percakapan sebelumnya memang membahas pertanian
    if (recentHistory.isNotEmpty &&
        normalized.length <= 75 &&
        _followUpCues.any(normalized.contains)) {
      final hasAgriculturalHistory = recentHistory.reversed.take(4).any((m) {
        final t = m.text.toLowerCase();
        return _inScopeKeywords.any(t.contains);
      });
      if (hasAgriculturalHistory) return true;
    }

    // 6. Selain itu dianggap di luar cakupan SOLATERRA/pertanian
    return false;
  }
}
