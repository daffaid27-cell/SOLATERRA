import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';
import 'package:solaterra/features/solaspace/models/space_crop_spec.dart';

/// Konteks budidaya aktif lintas modul SOLATERRA.
///
/// Menyimpan komoditas standar dan ID rencana budidaya yang sedang aktif agar
/// pilihan di SOLASPACE / Tanaman / SOLAGROW dapat langsung digunakan kembali
/// oleh SOLACLIMATE, SOLASEED, SOLASOIL, SOLACARE, dan SOLAHARVEST tanpa
/// mengisi ulang.
class CultivationContext {
  final SpaceCropId activeCropId;
  final String? activePlanId;
  final String? activePlanTitle;
  final String? activeLocationLabel;
  final String? activePlantName;
  final DateTime? updatedAt;

  const CultivationContext({
    this.activeCropId = SpaceCropId.cabaiMerahBesar,
    this.activePlanId,
    this.activePlanTitle,
    this.activeLocationLabel,
    this.activePlantName,
    this.updatedAt,
  });

  bool get hasActivePlan =>
      activePlanId != null && activePlanId!.trim().isNotEmpty;

  String get activeCropName => activeCropId.displayName;

  CultivationContext copyWith({
    SpaceCropId? activeCropId,
    String? activePlanId,
    bool clearPlan = false,
    String? activePlanTitle,
    String? activeLocationLabel,
    String? activePlantName,
    DateTime? updatedAt,
  }) {
    return CultivationContext(
      activeCropId: activeCropId ?? this.activeCropId,
      activePlanId: clearPlan ? null : (activePlanId ?? this.activePlanId),
      activePlanTitle:
          clearPlan ? null : (activePlanTitle ?? this.activePlanTitle),
      activeLocationLabel: activeLocationLabel ?? this.activeLocationLabel,
      activePlantName: activePlantName ?? this.activePlantName,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'activeCropId': activeCropId.name,
      if (activePlanId != null && activePlanId!.isNotEmpty)
        'activePlanId': activePlanId,
      if (activePlanTitle != null && activePlanTitle!.isNotEmpty)
        'activePlanTitle': activePlanTitle,
      if (activeLocationLabel != null && activeLocationLabel!.isNotEmpty)
        'activeLocationLabel': activeLocationLabel,
      if (activePlantName != null && activePlantName!.isNotEmpty)
        'activePlantName': activePlantName,
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    };
  }

  factory CultivationContext.fromJson(Map<String, dynamic> json) {
    final cropId = SolaterraCropCatalog.resolveCropId(
      json['activeCropId']?.toString(),
    );
    DateTime? parsedUpdatedAt;
    final rawDate = json['updatedAt']?.toString();
    if (rawDate != null && rawDate.isNotEmpty) {
      parsedUpdatedAt = DateTime.tryParse(rawDate);
    }
    return CultivationContext(
      activeCropId: cropId,
      activePlanId: json['activePlanId']?.toString(),
      activePlanTitle: json['activePlanTitle']?.toString(),
      activeLocationLabel: json['activeLocationLabel']?.toString(),
      activePlantName: json['activePlantName']?.toString(),
      updatedAt: parsedUpdatedAt,
    );
  }
}

/// Layanan ringan penyimpan konteks budidaya aktif lintas modul.
///
/// Tidak menggantikan penyimpanan modul masing-masing; hanya menyimpan pointer
/// `activeCropId` dan `activePlanId` agar antar-modul tetap sinkron.
class CultivationContextService {
  static const String storageKey = 'solaterra_active_cultivation_v1';

  const CultivationContextService();

  Future<CultivationContext> loadContext() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const CultivationContext();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return CultivationContext.fromJson(decoded);
      }
      if (decoded is Map) {
        return CultivationContext.fromJson(
          decoded.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
    } catch (_) {
      // Abaikan entri rusak dan kembalikan default aman.
    }
    return const CultivationContext();
  }

  Future<void> saveContext(CultivationContext context) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(context.toJson()));
    await CloudSyncService.instance.notifyLocalChange(localKey: storageKey);
  }

  Future<CultivationContext> setActiveCrop(
    SpaceCropId cropId, {
    String? plantName,
  }) async {
    final current = await loadContext();
    final next = current.copyWith(
      activeCropId: cropId,
      activePlantName: plantName ?? cropId.displayName,
      updatedAt: DateTime.now(),
    );
    await saveContext(next);
    return next;
  }

  Future<CultivationContext> setActivePlan({
    required SpaceCropId cropId,
    required String planId,
    required String planTitle,
    String? locationLabel,
  }) async {
    final current = await loadContext();
    final next = current.copyWith(
      activeCropId: cropId,
      activePlanId: planId,
      activePlanTitle: planTitle,
      activeLocationLabel: locationLabel ?? current.activeLocationLabel,
      activePlantName: cropId.displayName,
      updatedAt: DateTime.now(),
    );
    await saveContext(next);
    return next;
  }

  Future<CultivationContext> setActiveLocation(String locationLabel) async {
    final trimmed = locationLabel.trim();
    final current = await loadContext();
    if (trimmed.isEmpty) return current;
    final next = current.copyWith(
      activeLocationLabel: trimmed,
      updatedAt: DateTime.now(),
    );
    await saveContext(next);
    return next;
  }
}
