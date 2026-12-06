import 'dart:convert';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/cloud_sync/services/cloud_photo_storage_service.dart';
import 'package:solaterra/features/cloud_sync/services/cloud_sync_service.dart';
import 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_stub.dart'
    if (dart.library.io) 'package:solaterra/features/cloud_sync/services/photo_bytes_loader_io.dart';

/// Menampilkan gambar lintas perangkat (Web, Android, offline, & re-login)
/// secara aman dengan prioritas:
/// 1) [memoryBytes] langsung di memori
/// 2) file lokal [localPath] atau cache RAM sesi aktif ([cacheModule] + [cacheRecordId])
/// 3) private signed URL dari [cloudPhotoPath] melalui [photoGateway]
class CloudPhotoImage extends StatefulWidget {
  final String? localPath;
  final Uint8List? memoryBytes;
  final String? cloudPhotoPath;
  final String? cacheModule;
  final String? cacheRecordId;
  final CloudPhotoGateway? photoGateway;
  final CloudSyncService? syncService;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;

  const CloudPhotoImage({
    super.key,
    this.localPath,
    this.memoryBytes,
    this.cloudPhotoPath,
    this.cacheModule,
    this.cacheRecordId,
    this.photoGateway,
    this.syncService,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
  });

  @override
  State<CloudPhotoImage> createState() => _CloudPhotoImageState();
}

class _CloudPhotoImageState extends State<CloudPhotoImage> {
  Uint8List? _localBytes;
  String? _signedUrl;
  bool _loading = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _resolveSource();
  }

  String _sourceKey(CloudPhotoImage w) => [
        w.localPath?.trim() ?? '',
        identityHashCode(w.memoryBytes),
        w.cloudPhotoPath?.trim() ?? '',
        w.cacheModule?.trim() ?? '',
        w.cacheRecordId?.trim() ?? '',
        identityHashCode(w.photoGateway),
        identityHashCode(w.syncService),
      ].join('|');

  @override
  void didUpdateWidget(covariant CloudPhotoImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_sourceKey(oldWidget) != _sourceKey(widget)) {
      _resolveSource();
    }
  }

  Future<void> _resolveSource() async {
    final generation = ++_generation;
    bool stale() => !mounted || generation != _generation;

    _localBytes = null;
    _signedUrl = null;

    if (widget.memoryBytes != null && widget.memoryBytes!.isNotEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final local = widget.localPath?.trim() ?? '';
    if (!kIsWeb && local.isNotEmpty && localPhotoFileExistsSync(local)) {
      final bytes = await readLocalPhotoBytesIfExists(local);
      if (stale()) return;
      if (bytes != null && bytes.isNotEmpty) {
        setState(() {
          _localBytes = bytes;
          _loading = false;
        });
        return;
      }
    }

    final cacheModule = widget.cacheModule?.trim() ?? '';
    final cacheRecordId = widget.cacheRecordId?.trim() ?? '';
    if (cacheModule.isNotEmpty && cacheRecordId.isNotEmpty) {
      final sync = widget.syncService ?? CloudSyncService.instance;
      final cached = await sync.readCachedPhotoBytes(
        moduleName: cacheModule,
        recordId: cacheRecordId,
      );
      if (stale()) return;
      if (cached != null && cached.bytes.isNotEmpty) {
        setState(() {
          _localBytes = cached.bytes;
          _loading = false;
        });
        return;
      }
    }

    final cloudPath = widget.cloudPhotoPath?.trim() ?? '';
    if (cloudPath.isNotEmpty) {
      if (mounted) setState(() => _loading = true);
      final gateway = widget.photoGateway ?? CloudPhotoStorageService.instance;
      final url = await gateway.createSignedPhotoUrl(cloudPath);
      if (stale()) return;
      setState(() {
        _signedUrl = url;
        _loading = false;
      });
      return;
    }

    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final fallback = widget.placeholder ??
        Container(
          width: widget.width,
          height: widget.height,
          color: const Color(0xFFEDEBE2),
          alignment: Alignment.center,
          child: const Icon(
            Icons.image_not_supported_outlined,
            color: Colors.black38,
            size: 20,
          ),
        );

    final mem = widget.memoryBytes ?? _localBytes;
    if (mem != null && mem.isNotEmpty) {
      return Image.memory(
        mem,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    if (_signedUrl != null && _signedUrl!.isNotEmpty) {
      if (_signedUrl!.startsWith('data:')) {
        final commaIdx = _signedUrl!.indexOf(',');
        if (commaIdx != -1) {
          try {
            final bytes = base64Decode(_signedUrl!.substring(commaIdx + 1));
            if (bytes.isNotEmpty) {
              return Image.memory(
                bytes,
                width: widget.width,
                height: widget.height,
                fit: widget.fit,
                errorBuilder: (_, _, _) => fallback,
              );
            }
          } catch (_) {
            return fallback;
          }
        }
        return fallback;
      }
      if (_signedUrl!.startsWith('memory:')) {
        return fallback;
      }
      return Image.network(
        _signedUrl!,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    if (_loading) {
      return Container(
        width: widget.width,
        height: widget.height,
        color: const Color(0xFFF3F1E8),
        alignment: Alignment.center,
        child: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return fallback;
  }
}
