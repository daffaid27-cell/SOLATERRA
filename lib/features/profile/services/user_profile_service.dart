import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/profile/models/user_profile.dart';

/// Layanan penyimpanan persisten profil SOLATERRA (cache lokal + Supabase Cloud).
class UserProfileService {
  static const String storageKey = 'solaterra_user_profile_v1';

  final CloudSyncService? syncService;

  const UserProfileService({this.syncService});

  CloudSyncService get _sync => syncService ?? CloudSyncService.instance;

  Future<UserProfile> _readLocalProfile(SharedPreferences prefs) async {
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const UserProfile();
    }
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      return UserProfile.fromJson(Map<String, dynamic>.from(decoded));
    }
    return const UserProfile();
  }

  Future<UserProfile> loadProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final local = await _readLocalProfile(prefs);
      if (_sync.isCloudReady) {
        final pulled = await _sync.pullProfileFromCloud();
        if (pulled) {
          return await _readLocalProfile(prefs);
        }
      }
      return local;
    } catch (_) {
      // Fallback aman bila data lokal rusak atau jaringan terputus.
    }
    return const UserProfile();
  }

  Future<UserProfile> saveProfile(UserProfile profile) async {
    final nameError = validateDisplayName(profile.displayName);
    if (nameError != null) {
      throw FormatException(nameError);
    }
    final sanitized = profile.copyWith(
      displayName: profile.displayName.trim(),
      location: profile.location.trim(),
      farmingFocus: profile.farmingFocus.trim(),
      updatedAt: DateTime.now(),
    );
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(
      storageKey,
      jsonEncode(sanitized.toJson()),
    );
    if (!ok) {
      throw Exception('Gagal menyimpan data profil ke penyimpanan lokal.');
    }
    await _sync.notifyLocalChange(
      localKey: storageKey,
      pushImmediately: false,
    );
    if (_sync.isCloudReady) {
      final report = await _sync.syncProfileNow();
      if (report.success) {
        try {
          return await _readLocalProfile(prefs);
        } catch (_) {}
      }
    }
    return sanitized;
  }

  static String? validateDisplayName(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Nama pengguna wajib diisi.';
    }
    if (trimmed.length < 2) {
      return 'Nama pengguna minimal 2 karakter.';
    }
    if (trimmed.length > 50) {
      return 'Nama pengguna maksimal 50 karakter.';
    }
    return null;
  }

  static String? validateLocation(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.length > 60) {
      return 'Nama lokasi maksimal 60 karakter.';
    }
    return null;
  }

  static String? validateFarmingFocus(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.length > 120) {
      return 'Fokus budidaya maksimal 120 karakter.';
    }
    return null;
  }
}
