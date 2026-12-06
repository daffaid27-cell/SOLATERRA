import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/solaly/models/solaly_message.dart';

/// Layanan penyimpanan lokal riwayat percakapan SOLALY menggunakan key
/// SharedPreferences terisolasi `solaly_conversations_v1`.
///
/// Tidak pernah menyentuh key milik modul lain.
class SolalyStorageService {
  static const String storageKey = 'solaly_conversations_v1';
  static const int maxStoredMessages = 50;

  final Future<SharedPreferences> Function() _prefsProvider;

  const SolalyStorageService({
    Future<SharedPreferences> Function()? prefsProvider,
  }) : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  /// Memuat riwayat percakapan valid secara defensif; entri rusak dilewati.
  Future<List<SolalyMessage>> loadMessages() async {
    try {
      final prefs = await _prefsProvider();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return const [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];

      final messages = <SolalyMessage>[];
      for (final item in decoded) {
        final parsed = SolalyMessage.fromJson(item);
        if (parsed != null) {
          messages.add(parsed);
        }
      }
      return _trimToLimit(messages);
    } catch (_) {
      return const [];
    }
  }

  /// Menyimpan daftar pesan dengan batas maksimal [maxStoredMessages] pesan terbaru.
  Future<List<SolalyMessage>> saveMessages(List<SolalyMessage> messages) async {
    final bounded = _trimToLimit(messages);
    final prefs = await _prefsProvider();
    await prefs.setString(
      storageKey,
      jsonEncode(bounded.map((m) => m.toJson()).toList()),
    );
    await CloudSyncService.instance.notifyLocalChange(localKey: storageKey);
    return bounded;
  }

  /// Menghapus seluruh riwayat percakapan SOLALY saja tanpa mengubah data modul lain.
  Future<void> clearMessages() async {
    final existing = await loadMessages();
    final prefs = await _prefsProvider();
    await prefs.setString(storageKey, '[]');
    await CloudSyncService.instance.notifyLocalChange(
      localKey: storageKey,
      deletedClientIds: existing.map((m) => m.id),
    );
  }

  static List<SolalyMessage> _trimToLimit(List<SolalyMessage> messages) {
    if (messages.length <= maxStoredMessages) {
      return List<SolalyMessage>.unmodifiable(messages);
    }
    return List<SolalyMessage>.unmodifiable(
      messages.sublist(messages.length - maxStoredMessages),
    );
  }
}
