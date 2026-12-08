import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controllers/theme_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../../core/utils/treatment_formatter.dart';

/// Quick Light / Dark / System theme menu button for any AppBar.
class HospitalThemeAction extends StatelessWidget {
  const HospitalThemeAction({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<ThemeController>()) {
      return const SizedBox.shrink();
    }
    final themeController = Get.find<ThemeController>();
    return Obx(() {
      final mode = themeController.currentThemeMode;
      final icon = switch (mode) {
        AppThemeMode.light => Icons.light_mode_rounded,
        AppThemeMode.dark => Icons.dark_mode_rounded,
        AppThemeMode.system => Icons.brightness_auto_rounded,
      };
      return PopupMenuButton<AppThemeMode>(
        tooltip: 'Switch Theme',
        icon: Icon(icon),
        onSelected: (mode) {
          HapticUtils.selection();
          themeController.setThemeMode(mode);
        },
        itemBuilder: (_) => [
          _item(
            context,
            AppThemeMode.light,
            Icons.light_mode_rounded,
            'Light',
            mode,
          ),
          _item(
            context,
            AppThemeMode.dark,
            Icons.dark_mode_rounded,
            'Dark',
            mode,
          ),
          _item(
            context,
            AppThemeMode.system,
            Icons.brightness_auto_rounded,
            'System',
            mode,
          ),
        ],
      );
    });
  }

  PopupMenuItem<AppThemeMode> _item(
    BuildContext context,
    AppThemeMode value,
    IconData icon,
    String label,
    AppThemeMode current,
  ) {
    final active = value == current;
    final primary = Theme.of(context).colorScheme.primary;
    return PopupMenuItem<AppThemeMode>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: active ? primary : null),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              fontWeight: active ? FontWeight.w600 : FontWeight.normal,
              color: active ? primary : null,
            ),
          ),
          if (active) ...[
            const Spacer(),
            Icon(Icons.check_rounded, size: 18, color: primary),
          ],
        ],
      ),
    );
  }
}

/// Color-coded clinical status pill badge adaptable to Light & Dark surfaces.
class HospitalStatusBadge extends StatelessWidget {
  const HospitalStatusBadge({required this.label, super.key, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? AppTheme.statusColor(label);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: isDark ? 0.2 : 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tone.withValues(alpha: isDark ? 0.45 : 0.3)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isDark ? Color.lerp(tone, Colors.white, 0.3) : tone,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Section header with optional "View All" button for inline listing previews.
class HospitalSectionHeader extends StatelessWidget {
  const HospitalSectionHeader({
    required this.title,
    super.key,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        if (onAction != null && actionLabel != null)
          TextButton.icon(
            onPressed: () {
              HapticUtils.light();
              onAction!();
            },
            icon: Text(actionLabel!),
            label: const Icon(Icons.arrow_forward_rounded, size: 16),
          ),
      ],
    );
  }
}

/// Consistent hospital search input box.
class HospitalSearchField extends StatelessWidget {
  const HospitalSearchField({
    required this.hintText,
    required this.onChanged,
    super.key,
    this.controller,
  });

  final String hintText;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(Icons.search_rounded),
        isDense: true,
      ),
    );
  }
}

/// Empty state placeholder matching hospital design tokens.
class HospitalEmptyState extends StatelessWidget {
  const HospitalEmptyState({
    required this.icon,
    required this.title,
    super.key,
    this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: scheme.primary),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}

/// Single key-value detail field inside [HospitalDetailSheet].
class HospitalDetailField {
  const HospitalDetailField({
    required this.label,
    required this.value,
    this.icon,
  });

  final String label;
  final String value;
  final IconData? icon;
}

/// Clean global-standard modal detail bottom sheet for inspecting any entity.
class HospitalDetailSheet {
  static Future<void> show(
    BuildContext context, {
    required String title,
    String? subtitle,
    String? badge,
    IconData icon = Icons.medical_information_rounded,
    required List<HospitalDetailField> fields,
    String? notesTitle,
    String? notes,
    List<Widget> actions = const [],
  }) {
    HapticUtils.light();
    final scheme = Theme.of(context).colorScheme;
    final visibleFields = fields
        .where((f) => f.value.trim().isNotEmpty && f.value.trim() != 'null')
        .toList();

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.62,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          builder: (_, scrollController) => ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: scheme.primary, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: Theme.of(ctx).textTheme.titleLarge),
                        if (subtitle != null && subtitle.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (badge != null && badge.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    HospitalStatusBadge(label: badge),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              const Divider(),
              const SizedBox(height: 14),
              ...visibleFields.map(
                (field) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (field.icon != null) ...[
                        Icon(
                          field.icon,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              field.label,
                              style: Theme.of(ctx).textTheme.labelSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              field.value,
                              style: Theme.of(ctx).textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (notes != null && notes.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.6,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notesTitle ?? 'Clinical Notes / Details',
                        style: Theme.of(ctx).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        notes.trim(),
                        style: Theme.of(ctx).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 20),
                Wrap(spacing: 10, runSpacing: 10, children: actions),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Renders AI clinical summary HTML/markdown cleanly without raw HTML tags.
class HospitalFormattedSummary extends StatelessWidget {
  const HospitalFormattedSummary({required this.rawSummary, super.key});

  final String rawSummary;

  @override
  Widget build(BuildContext context) {
    final blocks = parseSummaryBlocks(rawSummary);
    final scheme = Theme.of(context).colorScheme;

    if (blocks.isEmpty) {
      return const Text('No clinical summary available.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks.map((block) {
        if (block.isHeading) {
          return Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    block.text,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        if (block.isBullet) {
          return Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: scheme.secondary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    block.text,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(height: 1.45),
                  ),
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            block.text,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(height: 1.45),
          ),
        );
      }).toList(),
    );
  }
}
