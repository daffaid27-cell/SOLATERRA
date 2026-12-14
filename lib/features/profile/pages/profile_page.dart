import 'dart:convert';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:solaterra/core/theme/solaterra_design_system.dart';
import 'package:solaterra/features/auth/models/auth_account.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/widgets/cloud_photo_image.dart';
import 'package:solaterra/features/profile/models/user_profile.dart';
import 'package:solaterra/features/profile/services/user_profile_service.dart';

/// Halaman Profil SOLATERRA dengan formulir edit profil persisten,
/// integrasi akun cloud Supabase (username, email, sinkronisasi, logout),
/// validasi input, avatar preset/foto lokal, serta menu aplikasi fungsional.
class ProfilePage extends StatefulWidget {
  final UserProfileService service;
  final AuthAccount? authAccount;
  final Future<void> Function()? onLogout;

  const ProfilePage({
    super.key,
    this.service = const UserProfileService(),
    this.authAccount,
    this.onLogout,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const Color _forestGreen = Color(0xFFB45309);

  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _nameController = TextEditingController();
  final _locationController = TextEditingController();
  final _focusController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  UserProfile _profile = const UserProfile();
  UserAvatarPreset _draftAvatarPreset = UserAvatarPreset.leaf;
  String? _draftAvatarBase64;
  String? _draftAvatarStoragePath;
  String? _draftAvatarSyncHash;
  String _draftRole = UserProfile.roleOptions.first;

  bool _isLoading = true;
  bool _isEditing = false;
  bool _isSaving = false;
  bool _isManualSyncing = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _nameController.dispose();
    _locationController.dispose();
    _focusController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    final loaded = await widget.service.loadProfile();
    if (!mounted) return;
    setState(() {
      _profile = loaded;
      _syncDraftFromProfile(loaded);
      _isLoading = false;
    });
  }

  void _syncDraftFromProfile(UserProfile profile) {
    _nameController.text = profile.displayName;
    _locationController.text = profile.location;
    _focusController.text = profile.farmingFocus;
    _draftRole = UserProfile.roleOptions.contains(profile.role)
        ? profile.role
        : UserProfile.roleOptions.first;
    _draftAvatarPreset = profile.avatarPreset;
    _draftAvatarBase64 = profile.avatarBase64;
    _draftAvatarStoragePath = profile.avatarStoragePath;
    _draftAvatarSyncHash = profile.avatarSyncHash;
  }

  void _startEditing() {
    setState(() {
      _syncDraftFromProfile(_profile);
      _isEditing = true;
      _statusMessage = null;
      _statusIsError = false;
    });
  }

  void _cancelEditing() {
    setState(() {
      _syncDraftFromProfile(_profile);
      _isEditing = false;
      _statusMessage = null;
      _statusIsError = false;
    });
  }

  Future<void> _pickAvatarPhoto() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 320,
        maxHeight: 320,
        imageQuality: 75,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 512 * 1024) {
        if (!mounted) return;
        setState(() {
          _statusMessage = 'Ukuran foto terlalu besar. Pilih foto di bawah 500 KB.';
          _statusIsError = true;
        });
        return;
      }
      if (!mounted) return;
      setState(() {
        _draftAvatarBase64 = base64Encode(bytes);
        _draftAvatarStoragePath = null;
        _draftAvatarSyncHash = null;
        _statusMessage = null;
        _statusIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Tidak dapat memilih foto pada perangkat ini. Anda tetap bisa memilih avatar preset.';
        _statusIsError = true;
      });
    }
  }

  Future<void> _saveProfile() async {
    if (_isSaving) return;
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
      _statusMessage = null;
      _statusIsError = false;
    });

    try {
      final updated = _profile.copyWith(
        displayName: _nameController.text.trim(),
        role: _draftRole,
        location: _locationController.text.trim(),
        farmingFocus: _focusController.text.trim(),
        avatarPreset: _draftAvatarPreset,
        avatarBase64: _draftAvatarBase64,
        clearAvatarBase64: _draftAvatarBase64 == null,
        avatarStoragePath: _draftAvatarStoragePath,
        clearAvatarStoragePath: _draftAvatarStoragePath == null,
        avatarSyncHash: _draftAvatarSyncHash,
        clearAvatarSyncHash: _draftAvatarSyncHash == null,
      );
      final saved = await widget.service.saveProfile(updated);
      if (!mounted) return;
      setState(() {
        _profile = saved;
        _syncDraftFromProfile(saved);
        _isSaving = false;
        _isEditing = false;
        _statusMessage = 'Profil berhasil disimpan.';
        _statusIsError = false;
      });
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil berhasil disimpan.'),
          backgroundColor: _forestGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is FormatException
          ? e.message
          : 'Gagal menyimpan profil. Silakan coba lagi.';
      setState(() {
        _isSaving = false;
        _statusMessage = msg;
        _statusIsError = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: const Color(0xFFB71C1C)),
      );
    }
  }

  Uint8List? _decodeAvatar(String? rawBase64) {
    if (rawBase64 == null || rawBase64.isEmpty) return null;
    try {
      return base64Decode(rawBase64);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatarBytes = _decodeAvatar(
      _isEditing ? _draftAvatarBase64 : _profile.avatarBase64,
    );
    final activePreset = _isEditing
        ? _draftAvatarPreset
        : _profile.avatarPreset;

    final activeAvatarStoragePath =
        _isEditing ? _draftAvatarStoragePath : _profile.avatarStoragePath;
    final palette = SolaterraModulePalette.of(SolaterraModuleId.solafarm);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SolaterraGlassBackground(
        palette: palette,
        child: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: _forestGreen),
              )
            : ListView(
                key: const Key('profile_scroll_view'),
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Profil',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: _forestGreen,
                          ),
                        ),
                      ),
                      if (!_isEditing)
                        OutlinedButton.icon(
                          key: const Key('profile_edit_button'),
                          onPressed: _startEditing,
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit Profil'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _forestGreen,
                            side: BorderSide(
                              color: _forestGreen.withValues(alpha: 0.35),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Kartu Ringkasan Profil
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        _buildAvatarWidget(
                          bytes: avatarBytes,
                          cloudPhotoPath: activeAvatarStoragePath,
                          preset: activePreset,
                          size: 64,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _profile.effectiveDisplayName,
                                key: const Key('profile_display_name_text'),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: _forestGreen,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _profile.subtitleSummary,
                                key: const Key('profile_subtitle_text'),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.black54,
                                ),
                              ),
                              if (_profile.farmingFocus.trim().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEAF3EC),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _profile.farmingFocus.trim(),
                                    key: const Key('profile_focus_text'),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: _forestGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (_statusMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      key: const Key('profile_status_banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _statusIsError
                            ? const Color(0xFFFFEBEE)
                            : const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _statusIsError
                              ? const Color(0xFFC62828).withValues(alpha: 0.35)
                              : const Color(0xFF1B7F46).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _statusIsError
                                ? Icons.error_outline_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 18,
                            color: _statusIsError
                                ? const Color(0xFFB71C1C)
                                : const Color(0xFF1B7F46),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _statusMessage!,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _statusIsError
                                    ? const Color(0xFFB71C1C)
                                    : const Color(0xFF1B5E20),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (_isEditing) ...[
                    const SizedBox(height: 14),
                    _buildEditFormCard(avatarBytes),
                  ],

                  const SizedBox(height: 16),

                  // Menu Profil Fungsional
                  _ProfileMenuTile(
                    key: const Key('profile_menu_info'),
                    icon: Icons.person_outline_rounded,
                    title: 'Informasi Pengguna',
                    subtitle: _profile.isConfigured
                        ? 'Perbarui nama, peran, lokasi, atau foto profil'
                        : 'Lengkapi identitas profil lokal Anda',
                    onTap: _startEditing,
                  ),
                  _ProfileMenuTile(
                    key: const Key('profile_menu_settings'),
                    icon: Icons.settings_outlined,
                    title: 'Pengaturan Aplikasi',
                    subtitle: 'Ringkasan penyimpanan lokal & preferensi',
                    onTap: _showAppSettingsDialog,
                  ),
                  _ProfileMenuTile(
                    key: const Key('profile_menu_about'),
                    icon: Icons.info_outline_rounded,
                    title: 'Tentang SOLATERRA',
                    subtitle: 'Versi aplikasi & ekosistem 7 komoditas Solanaceae',
                    onTap: _showAboutDialog,
                  ),

                  if (widget.authAccount != null) ...[
                    _ProfileMenuTile(
                      key: const Key('profile_sync_now_button'),
                      icon: _isManualSyncing
                          ? Icons.sync_rounded
                          : Icons.cloud_sync_outlined,
                      title: _isManualSyncing
                          ? 'Menyinkronkan Cloud...'
                          : 'Sinkronkan Data Cloud',
                      subtitle:
                          'Akun ${widget.authAccount!.handleLabel} (${widget.authAccount!.email})',
                      onTap: _isManualSyncing ? () {} : _triggerManualSync,
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const Key('profile_logout_button'),
                        onPressed: _confirmAndLogout,
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text(
                          'Keluar dari Akun (Logout)',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFB71C1C),
                          side: const BorderSide(color: Color(0xFFC62828)),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  const Center(
                    child: Text(
                      'SOLATERRA v1.1.0',
                      style: TextStyle(color: Colors.black38, fontSize: 12),
                    ),
                  ),
                ],
              ),
      ),
      ),
    );
  }

  Widget _buildAvatarWidget({
    required Uint8List? bytes,
    String? cloudPhotoPath,
    required UserAvatarPreset preset,
    required double size,
  }) {
    final presetFallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: preset.color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Icon(preset.icon, color: Colors.white, size: size * 0.52),
    );

    if (bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    }
    if (cloudPhotoPath != null && cloudPhotoPath.trim().isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: CloudPhotoImage(
          cloudPhotoPath: cloudPhotoPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          placeholder: presetFallback,
        ),
      );
    }
    return presetFallback;
  }

  Widget _buildEditFormCard(Uint8List? avatarBytes) {
    return Container(
      key: const Key('profile_edit_form_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _forestGreen.withValues(alpha: 0.22)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Edit Profil Pengguna',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _forestGreen,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Data disimpan secara lokal di perangkat Anda untuk personalisasi SOLATERRA.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 14),

            // Avatar Preset & Foto Profil
            const Text(
              'Foto Profil / Avatar',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: _forestGreen,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final preset in UserAvatarPreset.values)
                  ChoiceChip(
                    key: Key('profile_avatar_preset_${preset.name}'),
                      selected:
                          _draftAvatarBase64 == null &&
                          _draftAvatarStoragePath == null &&
                          _draftAvatarPreset == preset,
                      onSelected: (_) {
                        setState(() {
                          _draftAvatarPreset = preset;
                          _draftAvatarBase64 = null;
                          _draftAvatarStoragePath = null;
                          _draftAvatarSyncHash = null;
                        });
                      },
                      avatar: Icon(
                        preset.icon,
                        size: 15,
                        color:
                            _draftAvatarBase64 == null &&
                                _draftAvatarStoragePath == null &&
                                _draftAvatarPreset == preset
                            ? Colors.white
                            : preset.color,
                      ),
                      label: Text(preset.label),
                      selectedColor: preset.color,
                      labelStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color:
                            _draftAvatarBase64 == null &&
                                _draftAvatarStoragePath == null &&
                                _draftAvatarPreset == preset
                            ? Colors.white
                            : Colors.black87,
                      ),
                      showCheckmark: false,
                    ),
                OutlinedButton.icon(
                  key: const Key('profile_pick_photo_button'),
                  onPressed: _isSaving ? null : _pickAvatarPhoto,
                  icon: const Icon(Icons.photo_library_outlined, size: 15),
                  label: Text(
                    (avatarBytes != null || _draftAvatarStoragePath != null)
                        ? 'Ganti Foto'
                        : 'Pilih Foto',
                  ),
                ),
                if (avatarBytes != null || _draftAvatarStoragePath != null)
                  TextButton(
                    key: const Key('profile_remove_photo_button'),
                    onPressed: _isSaving
                        ? null
                        : () => setState(() {
                            _draftAvatarBase64 = null;
                            _draftAvatarStoragePath = null;
                            _draftAvatarSyncHash = null;
                          }),
                    child: const Text('Hapus Foto'),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // Nama Pengguna
            TextFormField(
              key: const Key('profile_name_field'),
              controller: _nameController,
              enabled: !_isSaving,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Nama Pengguna *',
                hintText: 'Contoh: Budi Santoso',
                prefixIcon: const Icon(Icons.person_outline_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              validator: UserProfileService.validateDisplayName,
            ),
            const SizedBox(height: 12),

            // Peran Budidaya
            DropdownButtonFormField<String>(
              key: const Key('profile_role_dropdown'),
              initialValue: _draftRole,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Peran Budidaya',
                prefixIcon: const Icon(Icons.badge_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              items: UserProfile.roleOptions
                  .map(
                    (role) => DropdownMenuItem<String>(
                      value: role,
                      child: Text(role),
                    ),
                  )
                  .toList(),
              onChanged: _isSaving
                  ? null
                  : (val) {
                      if (val != null) setState(() => _draftRole = val);
                    },
            ),
            const SizedBox(height: 12),

            // Lokasi / Daerah
            TextFormField(
              key: const Key('profile_location_field'),
              controller: _locationController,
              enabled: !_isSaving,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Lokasi / Daerah (Opsional)',
                hintText: 'Contoh: Lembang, Bandung Barat',
                prefixIcon: const Icon(Icons.location_on_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              validator: UserProfileService.validateLocation,
            ),
            const SizedBox(height: 12),

            // Fokus Budidaya
            TextFormField(
              key: const Key('profile_focus_field'),
              controller: _focusController,
              enabled: !_isSaving,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Fokus Budidaya (Opsional)',
                hintText: 'Contoh: Budidaya Cabai Merah & Tomat polybag',
                prefixIcon: const Icon(Icons.spa_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              validator: UserProfileService.validateFarmingFocus,
            ),
            const SizedBox(height: 16),

            // Tombol Batal & Simpan
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('profile_cancel_button'),
                    onPressed: _isSaving ? null : _cancelEditing,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _forestGreen,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    key: const Key('profile_save_button'),
                    onPressed: _isSaving ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _forestGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Simpan',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _triggerManualSync() async {
    final account = widget.authAccount;
    if (account == null || _isManualSyncing) return;
    setState(() => _isManualSyncing = true);
    try {
      final report = await CloudSyncService.instance.syncNow(account);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            report.success
                ? (report.errorMessage ??
                    'Sinkronisasi cloud berhasil (${report.uploadedCount} diunggah, ${report.downloadedCount} dimuat).')
                : (report.errorMessage ?? 'Sinkronisasi cloud gagal.'),
          ),
          backgroundColor: report.success
              ? _forestGreen
              : const Color(0xFFB71C1C),
        ),
      );
      if (report.success) {
        await _loadProfile();
      }
    } finally {
      if (mounted) {
        setState(() => _isManualSyncing = false);
      }
    }
  }

  Future<void> _confirmAndLogout() async {
    final hasPending = await CloudSyncService.instance.hasPendingLocalChanges(
      widget.authAccount?.userId,
    );
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Keluar dari Akun?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: _forestGreen,
          ),
        ),
        content: Text(
          hasPending
              ? 'Masih ada perubahan lokal yang belum tersinkron ke cloud. Saat keluar, perubahan akan coba dikirim terlebih dahulu atau diamankan untuk login akun ini berikutnya.'
              : 'Sesi login dan cache lokal pada perangkat ini akan dibersihkan. Seluruh data yang sudah tersinkron tetap aman tersimpan di akun cloud Anda.',
          style: const TextStyle(
            fontSize: 12.5,
            color: Colors.black87,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('profile_confirm_logout_button'),
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB71C1C),
            ),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true && widget.onLogout != null) {
      try {
        await widget.onLogout!();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal keluar dari akun: $e'),
            backgroundColor: const Color(0xFFB71C1C),
          ),
        );
      }
    }
  }

  Future<void> _showAppSettingsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Pengaturan Aplikasi',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: _forestGreen,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Penyimpanan: Lokal (SharedPreferences)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Status Profil: ${_profile.isConfigured ? "Tersimpan (${_profile.effectiveDisplayName})" : "Belum diatur"}',
              style: const TextStyle(fontSize: 12.5, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            const Text(
              'Seluruh riwayat budidaya SOLAGROW, SOLACLIMATE, SOLAFARM, dan percakapan SOLALY tersimpan aman secara lokal di perangkat ini.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAboutDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Tentang SOLATERRA',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: _forestGreen,
          ),
        ),
        content: const Text(
          'SOLATERRA v1.1.0 adalah aplikasi manajemen budidaya tanaman Solanaceae terintegrasi '
          '(Cabai Merah Besar, Cabai Rawit, Tomat Determinate, Tomat Indeterminate, Terong Ungu, '
          'Kentang Konsumsi, dan Paprika) dari persiapan lahan hingga panen.',
          style: TextStyle(fontSize: 12.5, color: Colors.black87, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ProfileMenuTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF3EC),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: const Color(0xFF24543A), size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: Color(0xFF24543A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.black38,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
