import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/study_circle_model.dart';
import '../theme/app_colors.dart';

class UserAvatarWidget extends StatelessWidget {
  const UserAvatarWidget({
    super.key,
    required this.name,
    this.photoBase64,
    this.photoUrl,
    this.avatarId,
    this.radius = 20,
    this.borderWidth = 0,
    this.borderColor = Colors.white,
  });

  final String name;
  final String? photoBase64;
  final String? photoUrl;
  final String? avatarId;
  final double radius;
  final double borderWidth;
  final Color borderColor;

  Uint8List? _decodeBytes(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final clean = raw.contains(',') ? raw.split(',').last : raw;
      return base64Decode(clean.trim());
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final bytes = _decodeBytes(photoBase64);
    final url = photoUrl?.trim() ?? '';
    final avId = avatarId?.trim() ?? '';
    final initial =
        name.trim().isEmpty ? 'S' : name.trim()[0].toUpperCase();

    Widget fallback() {
      if (avId.isNotEmpty) {
        final opt = CircleAvatarCatalog.byId(avId);
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: opt.bgColors,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(opt.icon, size: radius * 0.95, color: Colors.white),
        );
      }

      return Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primary, AppColors.secondary],
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          initial,
          style: TextStyle(
            color: Colors.white,
            fontSize: radius * 0.78,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    Widget content;
    if (bytes != null) {
      content = Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback(),
      );
    } else if (url.isNotEmpty) {
      content = Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    } else {
      content = fallback();
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: borderWidth > 0
            ? Border.all(color: borderColor, width: borderWidth)
            : null,
        boxShadow: borderWidth > 0
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: ClipOval(child: content),
    );
  }
}
