import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/utils/haptic_utils.dart';

/// Resolves a backend profile image path or URL into a loadable network URL.
///
/// Handles `null`, empty strings, `"null"`, `"undefined"`, relative paths
/// (e.g. `doctors/doc-1.png` or `/patients/pat-1.png`), and full `http(s)` URLs.
String? resolveBackendImageUrl(dynamic raw) {
  if (raw == null) return null;
  final trimmed = raw.toString().trim();
  if (trimmed.isEmpty ||
      trimmed.toLowerCase() == 'null' ||
      trimmed.toLowerCase() == 'undefined') {
    return null;
  }
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }
  if (trimmed.startsWith('data:image/')) {
    return trimmed;
  }

  var origin = ApiEndpoints.baseUrl.trim();
  if (origin.endsWith('/')) {
    origin = origin.substring(0, origin.length - 1);
  }
  if (origin.endsWith('/api')) {
    origin = origin.substring(0, origin.length - 4);
  }
  final cleanPath = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
  if (cleanPath.isEmpty) return null;
  return '$origin/$cleanPath';
}

/// Decodes a `data:image/...;base64,...` URI into bytes if valid.
Uint8List? tryDecodeDataImage(String? value) {
  if (value == null || !value.startsWith('data:image/')) return null;
  final commaIdx = value.indexOf(',');
  if (commaIdx < 0 || commaIdx + 1 >= value.length) return null;
  try {
    return base64Decode(value.substring(commaIdx + 1));
  } catch (_) {
    return null;
  }
}

/// Opens a full-screen pinch-to-zoom preview dialog for a profile image.
Future<void> showProfileImagePreview(
  BuildContext context, {
  required String imageUrl,
  String? title,
}) {
  final scheme = Theme.of(context).colorScheme;
  final dataBytes = tryDecodeDataImage(imageUrl);

  return showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (title != null && title.trim().isNotEmpty) ...[
                Text(
                  title.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.68,
                    maxWidth: MediaQuery.sizeOf(ctx).width * 0.9,
                  ),
                  child: InteractiveViewer(
                    maxScale: 4,
                    child: dataBytes != null
                        ? Image.memory(dataBytes, fit: BoxFit.contain)
                        : CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.contain,
                            placeholder: (_, __) => SizedBox(
                              width: 120,
                              height: 120,
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                            errorWidget: (_, __, ___) => const SizedBox(
                              width: 180,
                              height: 180,
                              child: ColoredBox(
                                color: Color(0xFF1E293B),
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white70,
                                  size: 48,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.of(ctx).pop(),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black54,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Reusable profile avatar supporting network URLs, data URIs, and styled
/// initial/icon fallbacks across all roles, cards, and detail sheets.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    this.imageUrl,
    this.name,
    this.size = 42,
    this.borderRadius,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.borderWidth = 1,
    this.fallbackIcon,
    this.fontSize,
    this.enablePreview = false,
  });

  final dynamic imageUrl;
  final String? name;
  final double size;
  final double? borderRadius;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final double borderWidth;
  final IconData? fallbackIcon;
  final double? fontSize;
  final bool enablePreview;

  String _initial() {
    final raw = (name ?? '').trim();
    if (raw.isEmpty) return '';
    final cleaned = raw
        .replaceFirst(RegExp(r'^dr\.?\s*', caseSensitive: false), '')
        .trim();
    if (cleaned.isNotEmpty) return cleaned[0].toUpperCase();
    return raw[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg =
        backgroundColor ??
        scheme.primary.withValues(alpha: isDark ? 0.2 : 0.12);
    final fg =
        foregroundColor ??
        (isDark
            ? Color.lerp(scheme.primary, Colors.white, 0.25)!
            : scheme.primary);
    final border = borderColor ?? scheme.primary.withValues(alpha: 0.28);
    final resolvedUrl = resolveBackendImageUrl(imageUrl);
    final dataBytes = tryDecodeDataImage(resolvedUrl);
    final initial = _initial();
    final radius = borderRadius != null
        ? BorderRadius.circular(borderRadius!)
        : BorderRadius.circular(size / 2);

    Widget buildFallback() {
      if (initial.isNotEmpty) {
        return Center(
          child: Text(
            initial,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: fontSize ?? (size * 0.38).clamp(11.0, 28.0),
            ),
          ),
        );
      }
      return Center(
        child: Icon(
          fallbackIcon ?? Icons.person_rounded,
          color: fg,
          size: (size * 0.52).clamp(14.0, 36.0),
        ),
      );
    }

    Widget content;
    if (dataBytes != null) {
      content = Image.memory(
        dataBytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => buildFallback(),
      );
    } else if (resolvedUrl != null) {
      content = CachedNetworkImage(
        imageUrl: resolvedUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, __) => buildFallback(),
        errorWidget: (_, __, ___) => buildFallback(),
      );
    } else {
      content = buildFallback();
    }

    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: borderRadius != null ? radius : null,
        shape: borderRadius != null ? BoxShape.rectangle : BoxShape.circle,
        border: Border.all(color: border, width: borderWidth),
      ),
      clipBehavior: Clip.antiAlias,
      child: ClipRRect(borderRadius: radius, child: content),
    );

    if (!enablePreview || resolvedUrl == null) {
      return avatar;
    }

    return GestureDetector(
      onTap: () {
        HapticUtils.light();
        showProfileImagePreview(context, imageUrl: resolvedUrl, title: name);
      },
      child: avatar,
    );
  }
}

/// Interactive profile photo selector (Camera / Gallery / Remove) for edit forms.
class ProfilePhotoPicker extends StatelessWidget {
  const ProfilePhotoPicker({
    super.key,
    required this.displayName,
    required this.onImagePicked,
    required this.onImageRemoved,
    this.existingImageUrl,
    this.pickedBytes,
    this.removed = false,
    this.size = 88,
  });

  final String displayName;
  final String? existingImageUrl;
  final Uint8List? pickedBytes;
  final bool removed;
  final void Function(Uint8List bytes, String base64Data) onImagePicked;
  final VoidCallback onImageRemoved;
  final double size;

  Future<void> _pick(BuildContext context, ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) return;
      onImagePicked(bytes, base64Encode(bytes));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not pick image: $e')));
      }
    }
  }

  void _showSourceSheet(BuildContext context) {
    HapticUtils.selection();
    final hasImage =
        pickedBytes != null ||
        (!removed && resolveBackendImageUrl(existingImageUrl) != null);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pick(context, ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a Photo'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pick(context, ImageSource.camera);
              },
            ),
            if (hasImage)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(ctx).colorScheme.error,
                ),
                title: Text(
                  'Remove Photo',
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onImageRemoved();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final resolvedExisting = removed
        ? null
        : resolveBackendImageUrl(existingImageUrl);
    final hasAnyImage = pickedBytes != null || resolvedExisting != null;

    Widget avatarContent;
    if (pickedBytes != null) {
      avatarContent = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: scheme.primary.withValues(alpha: 0.4),
            width: 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.memory(pickedBytes!, fit: BoxFit.cover),
      );
    } else {
      avatarContent = AppAvatar(
        imageUrl: resolvedExisting,
        name: displayName,
        size: size,
        borderColor: scheme.primary.withValues(alpha: 0.35),
        borderWidth: 2,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => _showSourceSheet(context),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              avatarContent,
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: scheme.surface, width: 2),
                  ),
                  child: Icon(
                    Icons.camera_alt_rounded,
                    size: 16,
                    color: scheme.onPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton.icon(
              onPressed: () => _showSourceSheet(context),
              icon: const Icon(Icons.photo_camera_outlined, size: 16),
              label: Text(hasAnyImage ? 'Change Photo' : 'Upload Photo'),
            ),
            if (hasAnyImage)
              TextButton.icon(
                onPressed: () {
                  HapticUtils.selection();
                  onImageRemoved();
                },
                style: TextButton.styleFrom(foregroundColor: scheme.error),
                icon: const Icon(Icons.close_rounded, size: 16),
                label: const Text('Remove'),
              ),
          ],
        ),
      ],
    );
  }
}
