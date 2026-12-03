import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_database_gateway.dart';

/// Hasil satu siklus sinkronisasi / migrasi cloud SOLATERRA.
class CloudSyncReport {
  final bool success;
  final bool migratedLocalData;
  final int uploadedCount;
  final int downloadedCount;
  final String? errorMessage;

  const CloudSyncReport({
    required this.success,
    this.migratedLocalData = false,
    this.uploadedCount = 0,
    this.downloadedCount = 0,
    this.errorMessage,
  });
}

/// Layanan sinkronisasi lintas perangkat & migrasi aman data lokal ke Supabase Cloud.
///
/// Menjaga:
/// 1. Migrasi idempoten data `SharedPreferences` lama ke akun pengguna saat login
///    pertama (memakai `(user_id, client_id)` sehingga tidak pernah terjadi duplikasi).
/// 2. Unduh otomatis seluruh data milik `user_id` ke cache lokal agar semua modul
///    SOLATERRA langsung menampilkan data akun yang aktif.
/// 3. Pembersihan cache lokal secara aman saat logout tanpa menghapus data cloud,
///    sehingga akun berbeda pada perangkat yang sama tidak pernah bercampur.
class CloudSyncService {
  static final CloudSyncService instance = CloudSyncService();

  static const String _activeUserPrefsKey = 'solaterra_cloud_active_user_id';
  static const String _migrationFlagPrefix = 'solaterra_migrated_to_user_';

  /// Seluruh key penyimpanan lokal modul SOLATERRA yang disinkronkan ke cloud.
  static const List<String> syncedLocalKeys = [
    'solaterra_user_profile_v1',
    'solagrow_records',
    'solaharvest_records',
    'solaseed_records_v1',
    'solasoil_analyses_v1',
    'solacare_records',
    'solaspace_plan_records',
    'solaspace_ai_garden_records',
    'solaspace_ai_garden_visualizations',
    'solaclimate_weather_history_v1',
    'solaclimate_location_prefs',
    'solaclimate_selected_crop',
    'solaly_conversations_v1',
    'solafarm_state_v1',
    'solaterra_active_cultivation_v1',
  ];

  final CloudDatabaseGateway _gateway;
  final Future<SharedPreferences> Function() _prefsProvider;

  AuthAccount? _activeAccount;
  DateTime? _lastSyncedAt;

  CloudSyncService({
    CloudDatabaseGateway? gateway,
    Future<SharedPreferences> Function()? prefsProvider,
  }) : _gateway = gateway ?? const SupabaseCloudDatabaseGateway(),
       _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  AuthAccount? get activeAccount => _activeAccount;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  bool get isCloudReady => _gateway.isAvailable && _activeAccount != null;

  /// Dipanggil saat sesi login aktif terdeteksi atau setelah login/daftar berhasil:
  /// 1) Bila ada data lokal lama yang belum termigrasi (milik pre-login / user sama),
  ///    unggah secara idempoten ke cloud.
  /// 2) Tarik seluruh data milik [account] dari cloud ke cache lokal.
  Future<CloudSyncReport> syncOnLogin(AuthAccount account) async {
    _activeAccount = account;
    if (!_gateway.isAvailable) {
      return const CloudSyncReport(
        success: false,
        errorMessage: 'Database cloud Supabase belum terkonfigurasi.',
      );
    }

    try {
      final prefs = await _prefsProvider();
      final previousUserId = prefs.getString(_activeUserPrefsKey);

      // Jika perangkat sebelumnya dipakai akun BERBEDA, bersihkan cache lokal dulu
      // agar data akun lama tidak pernah terbawa ke akun baru.
      if (previousUserId != null &&
          previousUserId.isNotEmpty &&
          previousUserId != account.userId) {
        await _clearSyncedLocalKeys(prefs);
      }

      var uploaded = 0;
      var didMigrate = false;
      final migrationKey = '$_migrationFlagPrefix${account.userId}';
      final alreadyMigrated = prefs.getBool(migrationKey) == true;

      if (!alreadyMigrated &&
          (previousUserId == null || previousUserId == account.userId)) {
        uploaded = await _pushAllLocalToCloud(prefs, account);
        await prefs.setBool(migrationKey, true);
        didMigrate = uploaded > 0;
      }

      await prefs.setString(_activeUserPrefsKey, account.userId);
      final downloaded = await _pullAllCloudToLocal(prefs, account);
      _lastSyncedAt = DateTime.now();

      return CloudSyncReport(
        success: true,
        migratedLocalData: didMigrate,
        uploadedCount: uploaded,
        downloadedCount: downloaded,
      );
    } catch (e) {
      return CloudSyncReport(
        success: false,
        errorMessage: 'Sinkronisasi cloud gagal: $e',
      );
    }
  }

  /// Mendorong seluruh perubahan lokal terbaru ke cloud untuk akun yang sedang login.
  Future<CloudSyncReport> pushLocalChanges([AuthAccount? overrideAccount]) async {
    final account = overrideAccount ?? _activeAccount;
    if (!_gateway.isAvailable || account == null) {
      return const CloudSyncReport(success: false);
    }
    try {
      final prefs = await _prefsProvider();
      final uploaded = await _pushAllLocalToCloud(prefs, account);
      _lastSyncedAt = DateTime.now();
      return CloudSyncReport(success: true, uploadedCount: uploaded);
    } catch (e) {
      return CloudSyncReport(success: false, errorMessage: '$e');
    }
  }

  /// Sinkronisasi dua arah penuh (push perubahan lokal lalu pull data terbaru dari cloud).
  Future<CloudSyncReport> syncNow([AuthAccount? overrideAccount]) async {
    final account = overrideAccount ?? _activeAccount;
    if (!_gateway.isAvailable || account == null) {
      return const CloudSyncReport(
        success: false,
        errorMessage: 'Belum terhubung ke sesi cloud.',
      );
    }
    try {
      final prefs = await _prefsProvider();
      final uploaded = await _pushAllLocalToCloud(prefs, account);
      final downloaded = await _pullAllCloudToLocal(prefs, account);
      _lastSyncedAt = DateTime.now();
      return CloudSyncReport(
        success: true,
        uploadedCount: uploaded,
        downloadedCount: downloaded,
      );
    } catch (e) {
      return CloudSyncReport(
        success: false,
        errorMessage: 'Sinkronisasi gagal: $e',
      );
    }
  }

  /// Menghapus cache lokal saat logout tanpa menghapus data apa pun di cloud.
  Future<void> clearLocalSessionCacheOnLogout() async {
    _activeAccount = null;
    _lastSyncedAt = null;
    final prefs = await _prefsProvider();
    await _clearSyncedLocalKeys(prefs);
    await prefs.remove(_activeUserPrefsKey);
  }

  Future<void> _clearSyncedLocalKeys(SharedPreferences prefs) async {
    for (final key in syncedLocalKeys) {
      await prefs.remove(key);
    }
  }

  // ---------------------------------------------------------------------------
  // PUSH: Lokal -> Supabase PostgreSQL (idempoten via ON CONFLICT)
  // ---------------------------------------------------------------------------
  Future<int> _pushAllLocalToCloud(
    SharedPreferences prefs,
    AuthAccount account,
  ) async {
    final uid = account.userId;
    var count = 0;

    // 1. Profil Pengguna
    final rawProfile = prefs.getString('solaterra_user_profile_v1');
    if (rawProfile != null && rawProfile.trim().isNotEmpty) {
      final decoded = _tryDecodeMap(rawProfile);
      if (decoded != null) {
        final name = (decoded['displayName']?.toString().trim() ?? '').isNotEmpty
            ? decoded['displayName'].toString().trim()
            : account.displayName;
        await _gateway.upsertRows(
          userId: uid,
          table: 'user_profiles',
          onConflict: 'user_id',
          rows: [
            {
              'full_name': name.length >= 2 ? name : 'Pengguna SOLATERRA',
              'username': account.username.trim().isNotEmpty
                  ? account.username
                      .trim()
                      .replaceAll(RegExp(r'\s+'), ' ')
                      .toLowerCase()
                  : 'user_${uid.replaceAll('-', '').substring(0, 8)}',
              'email': account.email,
              'role': decoded['role']?.toString() ?? 'Petani',
              'location': decoded['location']?.toString() ?? '',
              'farming_focus': decoded['farmingFocus']?.toString() ?? '',
              'avatar_preset': decoded['avatarPreset']?.toString() ?? 'leaf',
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          ],
        );
        count++;
      }
    }

    // 2. SOLAGROW
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solagrow_records',
      userId: uid,
      table: 'solagrow_plants',
      onConflict: 'user_id,client_id',
      toRow: (item) {
        final clientId = _stableClientId(item, fallbackParts: [
          item['name'],
          item['plantingDate'],
          item['cropId'],
        ]);
        return {
          'client_id': clientId,
          'name': item['name']?.toString() ?? 'Tanaman',
          'crop_id': item['cropId']?.toString() ?? 'cabaiMerahBesar',
          'planting_date':
              item['plantingDate']?.toString() ?? DateTime.now().toIso8601String(),
          'height_cm': (item['height'] as num?)?.toDouble() ?? 0.0,
          'payload_json': item,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        };
      },
    );

    // 3. SOLAHARVEST
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solaharvest_records',
      userId: uid,
      table: 'solaharvest_records',
      onConflict: 'user_id,client_id',
      toRow: (item) {
        final clientId = _stableClientId(item, fallbackParts: [
          item['plantName'],
          item['harvestDate'],
          item['weight'],
        ]);
        return {
          'client_id': clientId,
          'plant_name': item['plantName']?.toString() ?? 'Tanaman',
          'crop_id': item['cropId']?.toString() ?? 'cabaiMerahBesar',
          'harvest_date':
              item['harvestDate']?.toString() ?? DateTime.now().toIso8601String(),
          'weight_kg': (item['weight'] as num?)?.toDouble() ?? 0.0,
          'payload_json': item,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        };
      },
    );

    // 4. SOLASEED
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solaseed_records_v1',
      userId: uid,
      table: 'solaseed_records',
      onConflict: 'user_id,client_id',
      toRow: (item) {
        final clientId = _stableClientId(item, fallbackParts: [item['createdAt']]);
        return {
          'client_id': clientId,
          'plant_type': item['plantType']?.toString() ?? 'Belum dapat dipastikan',
          'sample_type': item['sampleType']?.toString() ?? 'tidak_pasti',
          'analysis_status': item['analysisStatus']?.toString() ?? 'Selesai',
          'payload_json': item,
          'created_at':
              item['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
        };
      },
    );

    // 5. SOLASOIL
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solasoil_analyses_v1',
      userId: uid,
      table: 'solasoil_records',
      onConflict: 'user_id,client_id',
      toRow: (item) {
        final clientId = _stableClientId(item, fallbackParts: [item['analyzedAtIso']]);
        return {
          'client_id': clientId,
          'is_photo_analysis': item['isPhotoAnalysis'] == true,
          'analysis_status': item['analysisStatus']?.toString() ?? 'Selesai',
          'payload_json': item,
          'analyzed_at':
              item['analyzedAtIso']?.toString() ?? DateTime.now().toIso8601String(),
        };
      },
    );

    // 6. SOLACARE
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solacare_records',
      userId: uid,
      table: 'solacare_records',
      onConflict: 'user_id,client_id',
      toRow: (item) {
        final clientId = _stableClientId(item, fallbackParts: [item['createdAt']]);
        return {
          'client_id': clientId,
          'plant_type': item['plantType']?.toString() ?? 'Deteksi Otomatis',
          'analysis_status': item['analysisStatus']?.toString() ?? 'Selesai',
          'payload_json': item,
          'created_at':
              item['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
        };
      },
    );

    // 7. SOLASPACE (Manual & AI Garden)
    for (final entry in const [
      ('solaspace_plan_records', 'manual'),
      ('solaspace_ai_garden_records', 'ai_garden'),
      ('solaspace_ai_garden_visualizations', 'ai_garden_visualization'),
    ]) {
      count += await _pushJsonListTable(
        prefs: prefs,
        localKey: entry.$1,
        userId: uid,
        table: 'solaspace_plans',
        onConflict: 'user_id,client_id,plan_kind',
        toRow: (item) {
          final clientId = _stableClientId(item, fallbackParts: [
            item['createdAt'],
            item['title'],
          ]);
          return {
            'client_id': clientId,
            'plan_kind': entry.$2,
            'payload_json': item,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          };
        },
      );
    }

    // 8. SOLACLIMATE History
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solaclimate_weather_history_v1',
      userId: uid,
      table: 'solaclimate_history',
      onConflict: 'user_id,client_id',
      toRow: (item) {
        final dateKey = item['dateKey']?.toString() ?? '';
        final loc = item['locationLabel']?.toString() ?? '';
        return {
          'client_id': '${dateKey}_${loc.toLowerCase()}',
          'date_key': dateKey,
          'location_label': loc,
          'payload_json': item,
          'recorded_at':
              item['recordedAt']?.toString() ?? DateTime.now().toIso8601String(),
        };
      },
    );

    // 9. SOLALY Conversations
    count += await _pushJsonListTable(
      prefs: prefs,
      localKey: 'solaly_conversations_v1',
      userId: uid,
      table: 'solaly_messages',
      onConflict: 'user_id,client_id',
      toRow: (item) {
        final clientId = _stableClientId(item, fallbackParts: [
          item['timestamp'],
          item['role'],
        ]);
        return {
          'client_id': clientId,
          'role': item['role']?.toString() ?? 'user',
          'text_content': item['text']?.toString() ?? '',
          'source': item['source']?.toString() ?? 'userInput',
          'payload_json': item,
          'created_at':
              item['timestamp']?.toString() ?? DateTime.now().toIso8601String(),
        };
      },
    );

    // 10. SOLAFARM State
    final rawFarm = prefs.getString('solafarm_state_v1');
    if (rawFarm != null && rawFarm.trim().isNotEmpty) {
      final decoded = _tryDecodeMap(rawFarm);
      if (decoded != null) {
        await _gateway.upsertRows(
          userId: uid,
          table: 'solafarm_states',
          onConflict: 'user_id',
          rows: [
            {
              'state_json': decoded,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          ],
        );
        count++;
      }
    }

    // 11. Auxiliary Module Preferences (KV)
    final kvRows = <Map<String, dynamic>>[];
    for (final key in const [
      'solaterra_active_cultivation_v1',
      'solaclimate_location_prefs',
      'solaclimate_selected_crop',
    ]) {
      final raw = prefs.getString(key);
      if (raw != null && raw.trim().isNotEmpty) {
        kvRows.add({
          'module_key': key,
          'payload_json': {'raw': raw},
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
    }
    if (kvRows.isNotEmpty) {
      await _gateway.upsertRows(
        userId: uid,
        table: 'user_module_kv',
        onConflict: 'user_id,module_key',
        rows: kvRows,
      );
      count += kvRows.length;
    }

    return count;
  }

  Future<int> _pushJsonListTable({
    required SharedPreferences prefs,
    required String localKey,
    required String userId,
    required String table,
    required String onConflict,
    required Map<String, dynamic> Function(Map<String, dynamic> item) toRow,
  }) async {
    final raw = prefs.getString(localKey);
    if (raw == null || raw.trim().isEmpty) return 0;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List || decoded.isEmpty) return 0;
      final rows = <Map<String, dynamic>>[];
      for (final entry in decoded) {
        if (entry is Map) {
          rows.add(toRow(Map<String, dynamic>.from(entry)));
        }
      }
      if (rows.isEmpty) return 0;
      await _gateway.upsertRows(
        userId: userId,
        table: table,
        rows: rows,
        onConflict: onConflict,
      );
      return rows.length;
    } catch (_) {
      return 0;
    }
  }

  // ---------------------------------------------------------------------------
  // PULL: Supabase PostgreSQL -> Lokal Cache (SharedPreferences)
  // ---------------------------------------------------------------------------
  Future<int> _pullAllCloudToLocal(
    SharedPreferences prefs,
    AuthAccount account,
  ) async {
    final uid = account.userId;
    var count = 0;

    // 1. Profil Pengguna
    final profileRow = await _gateway.fetchSingle(
      userId: uid,
      table: 'user_profiles',
    );
    if (profileRow != null) {
      final localProfile = {
        'displayName': profileRow['full_name']?.toString() ?? account.displayName,
        'role': profileRow['role']?.toString() ?? 'Petani',
        'location': profileRow['location']?.toString() ?? '',
        'farmingFocus': profileRow['farming_focus']?.toString() ?? '',
        'avatarPreset': profileRow['avatar_preset']?.toString() ?? 'leaf',
        'updatedAt':
            profileRow['updated_at']?.toString() ?? DateTime.now().toIso8601String(),
      };
      await prefs.setString(
        'solaterra_user_profile_v1',
        jsonEncode(localProfile),
      );
      count++;
    }

    // 2-6, 8-9: List tables
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solagrow_plants',
      localKey: 'solagrow_records',
      orderBy: 'updated_at',
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solaharvest_records',
      localKey: 'solaharvest_records',
      orderBy: 'harvest_date',
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solaseed_records',
      localKey: 'solaseed_records_v1',
      orderBy: 'created_at',
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solasoil_records',
      localKey: 'solasoil_analyses_v1',
      orderBy: 'analyzed_at',
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solacare_records',
      localKey: 'solacare_records',
      orderBy: 'created_at',
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solaclimate_history',
      localKey: 'solaclimate_weather_history_v1',
      orderBy: 'recorded_at',
    );
    count += await _pullListTable(
      prefs: prefs,
      userId: uid,
      table: 'solaly_messages',
      localKey: 'solaly_conversations_v1',
      orderBy: 'created_at',
      ascending: true,
    );

    // 7. SOLASPACE (3 plan_kind dipetakan kembali ke 3 key lokal)
    final spaceRows = await _gateway.fetchRows(
      userId: uid,
      table: 'solaspace_plans',
      orderBy: 'updated_at',
    );
    if (spaceRows.isNotEmpty) {
      final byKind = <String, List<dynamic>>{
        'manual': [],
        'ai_garden': [],
        'ai_garden_visualization': [],
      };
      for (final row in spaceRows) {
        final kind = row['plan_kind']?.toString() ?? '';
        final payload = row['payload_json'];
        if (byKind.containsKey(kind) && payload != null) {
          byKind[kind]!.add(payload);
        }
      }
      if (byKind['manual']!.isNotEmpty) {
        await prefs.setString(
          'solaspace_plan_records',
          jsonEncode(byKind['manual']),
        );
      }
      if (byKind['ai_garden']!.isNotEmpty) {
        await prefs.setString(
          'solaspace_ai_garden_records',
          jsonEncode(byKind['ai_garden']),
        );
      }
      if (byKind['ai_garden_visualization']!.isNotEmpty) {
        await prefs.setString(
          'solaspace_ai_garden_visualizations',
          jsonEncode(byKind['ai_garden_visualization']),
        );
      }
      count += spaceRows.length;
    }

    // 10. SOLAFARM
    final farmRow = await _gateway.fetchSingle(
      userId: uid,
      table: 'solafarm_states',
    );
    if (farmRow != null && farmRow['state_json'] is Map) {
      await prefs.setString(
        'solafarm_state_v1',
        jsonEncode(farmRow['state_json']),
      );
      count++;
    }

    // 11. Auxiliary KV
    final kvRows = await _gateway.fetchRows(
      userId: uid,
      table: 'user_module_kv',
    );
    for (final row in kvRows) {
      final key = row['module_key']?.toString() ?? '';
      final payload = row['payload_json'];
      if (key.isNotEmpty && payload is Map && payload['raw'] is String) {
        await prefs.setString(key, payload['raw'] as String);
        count++;
      }
    }

    return count;
  }

  Future<int> _pullListTable({
    required SharedPreferences prefs,
    required String userId,
    required String table,
    required String localKey,
    String? orderBy,
    bool ascending = false,
  }) async {
    final rows = await _gateway.fetchRows(
      userId: userId,
      table: table,
      orderBy: orderBy,
      ascending: ascending,
    );
    final payloads = rows
        .map((r) => r['payload_json'])
        .where((p) => p != null)
        .toList(growable: false);
    if (payloads.isNotEmpty) {
      await prefs.setString(localKey, jsonEncode(payloads));
    }
    return payloads.length;
  }

  Map<String, dynamic>? _tryDecodeMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  String _stableClientId(
    Map<String, dynamic> item, {
    required List<Object?> fallbackParts,
  }) {
    final id = item['id']?.toString().trim() ?? '';
    if (id.isNotEmpty) return id;
    final joined = fallbackParts
        .map((p) => (p ?? '').toString().trim())
        .where((s) => s.isNotEmpty)
        .join('_');
    return joined.isNotEmpty
        ? joined.replaceAll(RegExp(r'\s+'), '_')
        : 'rec_${item.toString().hashCode}';
  }
}
