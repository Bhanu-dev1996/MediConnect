import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:mediconnect/core/theme/app_theme.dart';

/// Displays a patient's profile photo from local preview bytes, a base64
/// `data:image/...` URI, or an `http(s)://` URL, falling back to initials or an icon.
class PatientAvatar extends StatefulWidget {
  const PatientAvatar({
    super.key,
    this.avatarUrl,
    this.previewBytes,
    this.fallbackInitials,
    this.fallbackIcon,
    this.radius = 24,
    this.backgroundColor,
    this.foregroundColor,
    this.initialsStyle,
  });

  final String? avatarUrl;
  final Uint8List? previewBytes;
  final String? fallbackInitials;
  final IconData? fallbackIcon;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final TextStyle? initialsStyle;

  @override
  State<PatientAvatar> createState() => _PatientAvatarState();
}

class _PatientAvatarState extends State<PatientAvatar> {
  Uint8List? _decodedDataUri;

  @override
  void initState() {
    super.initState();
    _decodedDataUri = _decodeDataUri(widget.avatarUrl);
  }

  @override
  void didUpdateWidget(covariant PatientAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatarUrl != widget.avatarUrl) {
      _decodedDataUri = _decodeDataUri(widget.avatarUrl);
    }
  }

  static Uint8List? _decodeDataUri(String? rawUrl) {
    if (rawUrl == null || !rawUrl.startsWith('data:image/')) return null;
    final marker = 'base64,';
    final idx = rawUrl.indexOf(marker);
    if (idx < 0) return null;
    try {
      return base64Decode(rawUrl.substring(idx + marker.length));
    } catch (_) {
      return null;
    }
  }

  Widget _buildFallback(Color fg) {
    final initials = widget.fallbackInitials?.trim();
    if (initials != null && initials.isNotEmpty) {
      return Text(
        initials,
        style: widget.initialsStyle ??
            TextStyle(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: widget.radius * 0.68,
            ),
      );
    }
    return Icon(
      widget.fallbackIcon ?? Icons.person_outline_rounded,
      size: widget.radius * 0.85,
      color: fg,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = widget.backgroundColor ??
        (isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer);
    final fg = widget.foregroundColor ??
        (isDark ? AppColors.secondary : AppColors.primary);
    final diameter = widget.radius * 2;
    final memoryBytes = widget.previewBytes ?? _decodedDataUri;
    final url = widget.avatarUrl?.trim() ?? '';
    final isNetworkUrl =
        url.startsWith('https://') || url.startsWith('http://');

    Widget child;
    if (memoryBytes != null) {
      child = ClipOval(
        child: Image.memory(
          memoryBytes,
          width: diameter,
          height: diameter,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Center(child: _buildFallback(fg)),
        ),
      );
    } else if (isNetworkUrl) {
      child = ClipOval(
        child: Image.network(
          url,
          width: diameter,
          height: diameter,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Center(child: _buildFallback(fg)),
        ),
      );
    } else {
      child = _buildFallback(fg);
    }

    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: bg,
      child: child,
    );
  }
}
