import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/auth/pages/auth_page.dart';
import 'package:solaterra/features/auth/services/auth_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/welcome/pages/solaterra_welcome_page.dart';

/// Gerbang autentikasi awal SOLATERRA:
/// - Memeriksa sesi Supabase Auth saat aplikasi dibuka.
/// - Jika belum login & [enableWelcomeScreen] aktif -> tampilkan [SolaterraWelcomePage]
///   yang mengarahkan pengguna ke [AuthPage] (Masuk atau Daftar Akun).
/// - Jika sudah login -> langsung sinkronisasi aman lalu masuk ke Beranda
///   tanpa kembali ke Welcome Screen maupun Login.
class AuthGate extends StatefulWidget {
  final AuthGateway authGateway;
  final CloudSyncService cloudSyncService;
  final bool enableWelcomeScreen;
  final bool enableUiPreviewMode;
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
    this.enableWelcomeScreen = false,
    this.enableUiPreviewMode = false,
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
  AuthScreenMode? _selectedAuthMode;
  Future<void>? _inFlightLoginSync;
  String? _syncingUserId;
  String? _completedSyncUserId;
  bool _inDemoPreview = false;

  static const AuthAccount _demoPreviewAccount = AuthAccount(
    userId: 'demo_preview_local',
    email: 'demo@solaterra.local',
    fullName: 'Petani Demo',
    username: 'petani_demo',
  );

  @override
  void initState() {
    super.initState();
    _account = widget.authGateway.currentAccount;
    if (_account != null) {
      _syncForAccount(_account!);
    } else if (widget.enableUiPreviewMode) {
      _inDemoPreview = true;
    }
    _authSub = widget.authGateway.authStateChanges.listen((nextAccount) {
      if (!mounted) return;
      if (nextAccount == null) {
        _completedSyncUserId = null;
        _syncingUserId = null;
        setState(() {
          _account = null;
          _isSyncing = false;
          _sessionGeneration++;
        });
      } else if (_account?.userId != nextAccount.userId ||
          (_completedSyncUserId != nextAccount.userId &&
              _syncingUserId != nextAccount.userId)) {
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
    if (_inFlightLoginSync != null && _syncingUserId == account.userId) {
      return _inFlightLoginSync!;
    }

    final completer = Completer<void>();
    _inFlightLoginSync = completer.future;
    _syncingUserId = account.userId;

    setState(() {
      _account = account;
      _isSyncing = true;
    });

    try {
      final resolved = await widget.authGateway.resolveCurrentAccount() ?? account;
      final active = resolved.userId == account.userId ? resolved : account;
      if (mounted &&
          (active.username != account.username ||
              active.fullName != account.fullName)) {
        setState(() => _account = active);
      }

      await widget.cloudSyncService.syncOnLogin(active);
      _completedSyncUserId = active.userId;
      if (!mounted) return;
      setState(() {
        _account = active;
        _isSyncing = false;
        _sessionGeneration++;
      });
    } catch (_) {
      // Tetap izinkan pengguna masuk ke aplikasi agar UI tidak macet di layar sync;
      // data lokal/dirty tetap aman untuk disinkronkan saat koneksi pulih.
      if (mounted) {
        setState(() {
          _isSyncing = false;
          _sessionGeneration++;
        });
      }
    } finally {
      if (identical(_inFlightLoginSync, completer.future)) {
        _inFlightLoginSync = null;
      }
      _syncingUserId = null;
      completer.complete();
    }
  }

  Future<void> _handleLogout() async {
    final current = _account;
    if (current != null && widget.cloudSyncService.isCloudReady) {
      final hasPending =
          await widget.cloudSyncService.hasPendingLocalChanges(current.userId);
      if (hasPending) {
        await widget.cloudSyncService.pushLocalChanges(current);
      }
    }

    await widget.authGateway.signOut();
    await widget.cloudSyncService.clearLocalSessionCacheOnLogout(
      preserveUnsyncedIfDirty: true,
    );
    _completedSyncUserId = null;
    _syncingUserId = null;
    if (!mounted) return;
    setState(() {
      _account = null;
      _isSyncing = false;
      _selectedAuthMode = null;
      _sessionGeneration++;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_inDemoPreview && _account == null) {
      return Column(
        children: [
          Material(
            color: const Color(0xFFF4B740),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.visibility_outlined,
                      size: 16,
                      color: Color(0xFF27352D),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'MODE PREVIEW UI (DEMO LOKAL) • Tanpa akses database produksi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF27352D),
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('exit_ui_preview_button'),
                      onPressed: () => setState(() => _inDemoPreview = false),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF1B4D2E),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Halaman Login',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: widget.authenticatedBuilder(
              context,
              _demoPreviewAccount,
              () async {
                if (mounted) setState(() => _inDemoPreview = false);
              },
            ),
          ),
        ],
      );
    }

    final activeAccount = _account;
    if (activeAccount == null) {
      final showWelcome =
          widget.enableWelcomeScreen && _selectedAuthMode == null;
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: slide, child: child),
          );
        },
        child: showWelcome
            ? SolaterraWelcomePage(
                key: const ValueKey('welcome_page'),
                onLoginPressed: () =>
                    setState(() => _selectedAuthMode = AuthScreenMode.login),
                onRegisterPressed: () =>
                    setState(() => _selectedAuthMode = AuthScreenMode.register),
              )
            : AuthPage(
                key: ValueKey(
                  'auth_page_${_selectedAuthMode ?? AuthScreenMode.login}',
                ),
                authGateway: widget.authGateway,
                initialMode: _selectedAuthMode ?? AuthScreenMode.login,
                onBackToWelcome: widget.enableWelcomeScreen
                    ? () => setState(() => _selectedAuthMode = null)
                    : null,
                onAuthenticated: _syncForAccount,
              ),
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
