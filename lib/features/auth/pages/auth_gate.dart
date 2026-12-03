import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/auth/pages/auth_page.dart';
import 'package:solaterra/features/auth/services/auth_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';

/// Gerbang autentikasi awal SOLATERRA:
/// - Memeriksa sesi Supabase Auth saat aplikasi dibuka.
/// - Jika belum login -> tampilkan [AuthPage].
/// - Jika sudah login -> jalankan migrasi/sinkronisasi aman lalu masuk ke Beranda.
class AuthGate extends StatefulWidget {
  final AuthGateway authGateway;
  final CloudSyncService cloudSyncService;
  final Widget Function(
    BuildContext context,
    AuthAccount account,
    Future<void> Function() onLogout,
  )
  authenticatedBuilder;

  const AuthGate({
    super.key,
    required this.authGateway,
    required this.cloudSyncService,
    required this.authenticatedBuilder,
  });

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  static const Color _forestGreen = Color(0xFF24543A);
  static const Color _botanicalCream = Color(0xFFF4F1E7);

  StreamSubscription<AuthAccount?>? _authSub;
  AuthAccount? _account;
  bool _isSyncing = false;
  int _sessionGeneration = 0;

  @override
  void initState() {
    super.initState();
    _account = widget.authGateway.currentAccount;
    if (_account != null) {
      _syncForAccount(_account!);
    }
    _authSub = widget.authGateway.authStateChanges.listen((nextAccount) {
      if (!mounted) return;
      if (nextAccount == null) {
        setState(() {
          _account = null;
          _isSyncing = false;
          _sessionGeneration++;
        });
      } else if (_account?.userId != nextAccount.userId) {
        _syncForAccount(nextAccount);
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> _syncForAccount(AuthAccount account) async {
    setState(() {
      _account = account;
      _isSyncing = true;
    });
    await widget.cloudSyncService.syncOnLogin(account);
    if (!mounted) return;
    setState(() {
      _isSyncing = false;
      _sessionGeneration++;
    });
  }

  Future<void> _handleLogout() async {
    await widget.cloudSyncService.clearLocalSessionCacheOnLogout();
    await widget.authGateway.signOut();
    if (!mounted) return;
    setState(() {
      _account = null;
      _isSyncing = false;
      _sessionGeneration++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeAccount = _account;
    if (activeAccount == null) {
      return AuthPage(
        authGateway: widget.authGateway,
        onAuthenticated: _syncForAccount,
      );
    }

    if (_isSyncing) {
      return Scaffold(
        backgroundColor: _botanicalCream,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: _forestGreen),
              const SizedBox(height: 14),
              Text(
                'Menyinkronkan data akun ${activeAccount.handleLabel}...',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _forestGreen,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return KeyedSubtree(
      key: ValueKey('auth_session_${activeAccount.userId}_$_sessionGeneration'),
      child: widget.authenticatedBuilder(context, activeAccount, _handleLogout),
    );
  }
}
