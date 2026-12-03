/// Peran pengirim pesan dalam percakapan SOLALY.
enum SolalyMessageRole {
  user('user'),
  assistant('assistant');

  final String wireName;

  const SolalyMessageRole(this.wireName);

  static SolalyMessageRole? fromWireName(Object? raw) {
    if (raw == null) return null;
    final normalized = raw.toString().trim().toLowerCase();
    for (final value in SolalyMessageRole.values) {
      if (value.wireName == normalized || value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return null;
  }
}

/// Sumber jawaban SOLALY untuk membedakan respons Gemini vs Asisten Lokal.
enum SolalyAnswerSource {
  userInput('Pengguna'),
  gemini('Gemini'),
  localAssistant('Asisten Lokal');

  final String label;

  const SolalyAnswerSource(this.label);

  static SolalyAnswerSource fromKey(
    Object? raw, {
    required SolalyMessageRole role,
  }) {
    if (role == SolalyMessageRole.user) {
      return SolalyAnswerSource.userInput;
    }
    if (raw != null) {
      final normalized = raw.toString().trim().toLowerCase();
      for (final value in SolalyAnswerSource.values) {
        if (value.name.toLowerCase() == normalized ||
            value.label.toLowerCase() == normalized) {
          return value;
        }
      }
    }
    return SolalyAnswerSource.localAssistant;
  }
}

/// Satu entri pesan percakapan SOLALY yang disimpan secara lokal.
class SolalyMessage {
  final String id;
  final SolalyMessageRole role;
  final String text;
  final DateTime timestamp;
  final SolalyAnswerSource source;
  final bool isFallbackFromError;

  const SolalyMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
    required this.source,
    this.isFallbackFromError = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'role': role.wireName,
      'text': text,
      'timestamp': timestamp.toIso8601String(),
      'source': source.name,
      if (isFallbackFromError) 'isFallbackFromError': true,
    };
  }

  /// Parser defensif terhadap JSON rusak atau field tidak lengkap.
  static SolalyMessage? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final role = SolalyMessageRole.fromWireName(raw['role']);
      final text = (raw['text'] ?? '').toString().trim();
      final timestamp = DateTime.tryParse(
        (raw['timestamp'] ?? '').toString().trim(),
      );
      if (role == null || text.isEmpty || timestamp == null) {
        return null;
      }

      final rawId = (raw['id'] ?? '').toString().trim();
      final id = rawId.isNotEmpty
          ? rawId
          : 'solaly_${timestamp.microsecondsSinceEpoch}';
      final source = SolalyAnswerSource.fromKey(raw['source'], role: role);
      final isFallback = raw['isFallbackFromError'] == true;

      return SolalyMessage(
        id: id,
        role: role,
        text: text,
        timestamp: timestamp,
        source: source,
        isFallbackFromError: isFallback,
      );
    } catch (_) {
      return null;
    }
  }
}
