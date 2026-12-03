import 'package:flutter/material.dart';

/// Preset avatar lokal agar pengguna tetap memiliki identitas visual
/// meskipun tidak mengunggah foto profil.
enum UserAvatarPreset {
  leaf('Daun Hijau', Icons.eco_rounded, Color(0xFF24543A)),
  sprout('Tunas Muda', Icons.spa_rounded, Color(0xFF2E7D32)),
  sun('Kebun Cerah', Icons.wb_sunny_rounded, Color(0xFFD97706)),
  harvest('Panen Raya', Icons.agriculture_rounded, Color(0xFF0284C7));

  final String label;
  final IconData icon;
  final Color color;

  const UserAvatarPreset(this.label, this.icon, this.color);

  static UserAvatarPreset fromKey(String? key) {
    for (final item in values) {
      if (item.name == key) return item;
    }
    return UserAvatarPreset.leaf;
  }
}

/// Model profil lokal pengguna SOLATERRA.
class UserProfile {
  static const List<String> roleOptions = [
    'Petani',
    'Penghobi Berkebun',
    'Pelajar / Mahasiswa',
    'Penyuluh / Agronomis',
  ];

  final String displayName;
  final String role;
  final String location;
  final String farmingFocus;
  final UserAvatarPreset avatarPreset;
  final String? avatarBase64;
  final DateTime? updatedAt;

  const UserProfile({
    this.displayName = '',
    this.role = 'Petani',
    this.location = '',
    this.farmingFocus = '',
    this.avatarPreset = UserAvatarPreset.leaf,
    this.avatarBase64,
    this.updatedAt,
  });

  bool get isConfigured => displayName.trim().isNotEmpty;

  String get effectiveDisplayName =>
      displayName.trim().isEmpty ? 'Pengguna SOLATERRA' : displayName.trim();

  String get subtitleSummary {
    if (!isConfigured) return 'Profil lokal belum diatur — ketuk Edit Profil';
    final parts = <String>[role];
    if (location.trim().isNotEmpty) parts.add(location.trim());
    return parts.join(' • ');
  }

  UserProfile copyWith({
    String? displayName,
    String? role,
    String? location,
    String? farmingFocus,
    UserAvatarPreset? avatarPreset,
    String? avatarBase64,
    bool clearAvatarBase64 = false,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      location: location ?? this.location,
      farmingFocus: farmingFocus ?? this.farmingFocus,
      avatarPreset: avatarPreset ?? this.avatarPreset,
      avatarBase64: clearAvatarBase64
          ? null
          : (avatarBase64 ?? this.avatarBase64),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'displayName': displayName.trim(),
      'role': role,
      'location': location.trim(),
      'farmingFocus': farmingFocus.trim(),
      'avatarPreset': avatarPreset.name,
      if (avatarBase64 != null && avatarBase64!.isNotEmpty)
        'avatarBase64': avatarBase64,
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    };
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawRole = json['role']?.toString() ?? 'Petani';
    final safeRole = roleOptions.contains(rawRole) ? rawRole : 'Petani';
    return UserProfile(
      displayName: json['displayName']?.toString() ?? '',
      role: safeRole,
      location: json['location']?.toString() ?? '',
      farmingFocus: json['farmingFocus']?.toString() ?? '',
      avatarPreset: UserAvatarPreset.fromKey(json['avatarPreset']?.toString()),
      avatarBase64: json['avatarBase64']?.toString(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}
