// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:solaterra/features/cultivation_flow/models/solaterra_crop_catalog.dart';

/// Menampilkan foto komoditas dari aset lokal dengan fallback visual yang
/// elegan bila gambar gagal dimuat.
class CropPhotoWidget extends StatelessWidget {
  final SolaterraCropProfile profile;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const CropPhotoWidget({
    super.key,
    required this.profile,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      profile.assetPath,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, _, _) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              profile.accentColor.withValues(alpha: 0.85),
              const Color(0xFF1F4D34),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        alignment: Alignment.center,
        child: Icon(
          profile.icon,
          size: 40,
          color: Colors.white.withValues(alpha: 0.9),
        ),
      ),
    );

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return image;
  }
}
