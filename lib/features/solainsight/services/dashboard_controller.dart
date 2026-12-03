import 'package:flutter/foundation.dart';

import 'package:solaterra/features/solainsight/models/dashboard_snapshot.dart';
import 'package:solaterra/features/solainsight/services/solainsight_aggregator_service.dart';

/// Controller read-only terpusat untuk mengelola [DashboardSnapshot] yang dipakai
/// bersama oleh Beranda dan SOLAINSIGHT.
///
/// Menggunakan pengamanan [_isDisposed] dan [_loadToken] agar:
/// - Refresh berulang yang saling mendahului tidak menimpa data terbaru dengan
///   respons lebih lama (anti race condition).
/// - `dispose()` saat operasi async masih berjalan tidak pernah memicu
///   `notifyListeners()` setelah dispose.
class DashboardController extends ChangeNotifier {
  final Future<DashboardSnapshot> Function() _snapshotLoader;

  DashboardSnapshot _snapshot = DashboardSnapshot.empty();
  bool _hasLoadedOnce = false;
  bool _isLoading = false;
  bool _isDisposed = false;
  int _loadToken = 0;
  String? _errorMessage;

  DashboardController({
    SolainsightAggregatorService? aggregatorService,
    Future<DashboardSnapshot> Function()? snapshotLoader,
  }) : _snapshotLoader =
           snapshotLoader ??
           (aggregatorService ?? SolainsightAggregatorService()).loadSnapshot;

  DashboardSnapshot get snapshot => _snapshot;
  bool get hasLoadedOnce => _hasLoadedOnce;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  @override
  void notifyListeners() {
    if (_isDisposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _loadToken++;
    super.dispose();
  }

  /// Memuat snapshot awal saat halaman dibuka pertama kali.
  Future<void> initialize() => refresh();

  /// Memuat ulang seluruh data read-only lintas modul secara aman.
  Future<void> refresh() async {
    if (_isDisposed) return;
    final token = ++_loadToken;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final nextSnapshot = await _snapshotLoader();
      if (_isDisposed || token != _loadToken) return;
      _snapshot = nextSnapshot;
      _hasLoadedOnce = true;
    } catch (_) {
      if (_isDisposed || token != _loadToken) return;
      _errorMessage = 'Gagal memuat ringkasan data budidaya.';
    } finally {
      if (!_isDisposed && token == _loadToken) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }
}
