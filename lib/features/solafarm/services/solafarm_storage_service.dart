import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/solafarm/models/solafarm_models.dart';

/// Penyimpanan lokal khusus SOLAFARM (`solafarm_state_v1`).
///
/// Sepenuhnya terisolasi dari data budidaya nyata SOLAGROW (`solagrow_records`),
/// SOLAHARVEST (`solaharvest_records`), dan seluruh modul SOLATERRA lainnya.
class SolaFarmStorageService {
  static const String storageKey = 'solafarm_state_v1';

  const SolaFarmStorageService();

  Future<SolaFarmState> loadState() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const SolaFarmState();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return SolaFarmState.fromJson(decoded);
      }
      if (decoded is Map) {
        return SolaFarmState.fromJson(
          decoded.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
    } catch (_) {
      // Abaikan entri rusak dan kembalikan state awal yang aman.
    }
    return const SolaFarmState();
  }

  Future<void> saveState(SolaFarmState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(state.toJson()));
    await CloudSyncService.instance.notifyLocalChange(localKey: storageKey);
  }
}
