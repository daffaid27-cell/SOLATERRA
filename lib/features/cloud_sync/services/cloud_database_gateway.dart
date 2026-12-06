import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:solaterra/features/auth/services/supabase_config.dart';

/// Abstraksi akses database cloud berelasi `user_id` (dilindungi RLS di Supabase).
abstract class CloudDatabaseGateway {
  bool get isAvailable;

  Future<void> upsertRows({
    required String userId,
    required String table,
    required List<Map<String, dynamic>> rows,
    required String onConflict,
  });

  Future<List<Map<String, dynamic>>> fetchRows({
    required String userId,
    required String table,
    String? orderBy,
    bool ascending = false,
  });

  Future<Map<String, dynamic>?> fetchSingle({
    required String userId,
    required String table,
  });

  Future<void> deleteRow({
    required String userId,
    required String table,
    required String clientId,
    String? planKind,
  });
}

/// Implementasi produksi menggunakan **Supabase PostgreSQL** (`supabase_flutter`).
class SupabaseCloudDatabaseGateway implements CloudDatabaseGateway {
  const SupabaseCloudDatabaseGateway();

  @override
  bool get isAvailable => SupabaseConfig.isInitialized;

  SupabaseClient? get _client => SupabaseConfig.clientOrNull;

  @override
  Future<void> upsertRows({
    required String userId,
    required String table,
    required List<Map<String, dynamic>> rows,
    required String onConflict,
  }) async {
    final client = _client;
    if (client == null || rows.isEmpty) return;
    final stamped = rows
        .map((r) => <String, dynamic>{...r, 'user_id': userId})
        .toList(growable: false);
    await client.from(table).upsert(stamped, onConflict: onConflict);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchRows({
    required String userId,
    required String table,
    String? orderBy,
    bool ascending = false,
  }) async {
    final client = _client;
    if (client == null) return const [];
    final base = client.from(table).select().eq('user_id', userId);
    final raw = orderBy != null
        ? await base.order(orderBy, ascending: ascending)
        : await base;
    return List<Map<String, dynamic>>.from(
      (raw as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  @override
  Future<Map<String, dynamic>?> fetchSingle({
    required String userId,
    required String table,
  }) async {
    final client = _client;
    if (client == null) return null;
    final row = await client
        .from(table)
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return Map<String, dynamic>.from(row);
  }

  @override
  Future<void> deleteRow({
    required String userId,
    required String table,
    required String clientId,
    String? planKind,
  }) async {
    final client = _client;
    if (client == null) return;
    var query = client
        .from(table)
        .delete()
        .eq('user_id', userId)
        .eq('client_id', clientId);
    if (planKind != null && planKind.isNotEmpty) {
      query = query.eq('plan_kind', planKind);
    }
    await query;
  }
}
