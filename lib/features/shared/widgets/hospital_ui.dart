import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controllers/theme_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../../core/utils/treatment_formatter.dart';
import 'app_avatar.dart';

/// Theme switching now lives exclusively in Settings; kept as a zero-size
/// widget so existing AppBar action slots stay clean without theme clutter.
class HospitalThemeAction extends StatelessWidget {
  const HospitalThemeAction({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Centered, icon-only theme selector for Settings screens (Light, Dark,
/// Pure Dark, System) without empty chip labels.
class HospitalThemeModePicker extends StatelessWidget {
  const HospitalThemeModePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Get.find<ThemeController>();
    final scheme = Theme.of(context).colorScheme;
    final pureDark =
        Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
    const options = [
      (AppThemeMode.light, Icons.light_mode_rounded, 'Light'),
      (AppThemeMode.dark, Icons.dark_mode_rounded, 'Dark'),
      (AppThemeMode.pureDark, Icons.contrast_rounded, 'Pure Dark'),
      (AppThemeMode.system, Icons.brightness_auto_rounded, 'System'),
    ];

    return Obx(() {
      final currentMode = theme.currentThemeMode;
      return Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: Tooltip(
                message: options[i].$3,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      HapticUtils.selection();
                      theme.setThemeMode(options[i].$1);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: currentMode == options[i].$1
                            ? scheme.primary.withValues(alpha: 0.14)
                            : (pureDark
                                  ? AppTheme.pureDarkContainerHigh
                                  : scheme.surfaceContainerHighest.withValues(
                                      alpha: 0.45,
                                    )),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: currentMode == options[i].$1
                              ? scheme.primary
                              : (pureDark
                                    ? AppTheme.pureDarkBorderColor
                                    : scheme.outlineVariant),
                          width: currentMode == options[i].$1 ? 1.4 : 1,
                        ),
                      ),
                      child: Icon(
                        options[i].$2,
                        size: 20,
                        color: currentMode == options[i].$1
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      );
    });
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
    required List<HospitalDetailField> fields,
    String? subtitle,
    String? badge,
    IconData icon = Icons.medical_information_rounded,
    String? imageUrl,
    String? notesTitle,
    String? notes,
    List<Widget> actions = const [],
  }) {
    HapticUtils.light();
    final scheme = Theme.of(context).colorScheme;
    final resolvedImage = resolveBackendImageUrl(imageUrl);
    final visibleFields = fields
        .where((f) => f.value.trim().isNotEmpty && f.value.trim() != 'null')
        .toList();

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final maxSheetHeight = MediaQuery.sizeOf(ctx).height * 0.88;
        final sheetTheme = Theme.of(ctx);
        final sheetScheme = sheetTheme.colorScheme;

        Widget buildFieldCard(HospitalDetailField field) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: sheetScheme.surfaceContainerHighest.withValues(
                alpha: 0.45,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: sheetScheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (field.icon != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      field.icon,
                      size: 16,
                      color: sheetScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        field.label,
                        style: sheetTheme.textTheme.labelSmall?.copyWith(
                          color: sheetScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        field.value,
                        style: sheetTheme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxSheetHeight),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Pinned header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (resolvedImage != null)
                        AppAvatar(
                          imageUrl: resolvedImage,
                          name: title,
                          size: 48,
                          borderRadius: 14,
                          enablePreview: true,
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(icon, color: scheme.primary, size: 24),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: sheetTheme.textTheme.titleLarge),
                            if (subtitle != null && subtitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                style: sheetTheme.textTheme.bodySmall,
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
                ),
                const Divider(height: 1),
                // Scrollable rearranged detail body
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (visibleFields.isNotEmpty)
                          LayoutBuilder(
                            builder: (_, constraints) {
                              final canTwoCol = constraints.maxWidth >= 320;
                              if (!canTwoCol) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (
                                      var i = 0;
                                      i < visibleFields.length;
                                      i++
                                    ) ...[
                                      buildFieldCard(visibleFields[i]),
                                      if (i < visibleFields.length - 1)
                                        const SizedBox(height: 8),
                                    ],
                                  ],
                                );
                              }

                              const spacing = 8.0;
                              final halfWidth =
                                  (constraints.maxWidth - spacing) / 2;
                              return Wrap(
                                spacing: spacing,
                                runSpacing: spacing,
                                children: visibleFields.map((field) {
                                  final isLongValue =
                                      field.value.contains('\n') ||
                                      field.value.length > 26 ||
                                      field.label.length > 22;
                                  return SizedBox(
                                    width: isLongValue
                                        ? constraints.maxWidth
                                        : halfWidth,
                                    child: buildFieldCard(field),
                                  );
                                }).toList(),
                              );
                            },
                          ),
                        if (notes != null && notes.trim().isNotEmpty) ...[
                          if (visibleFields.isNotEmpty)
                            const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: sheetScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: sheetScheme.outlineVariant,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  notesTitle ?? 'Clinical Notes / Details',
                                  style: sheetTheme.textTheme.labelMedium,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  notes.trim(),
                                  style: sheetTheme.textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // Pinned action bar so Edit / Delete buttons are always visible
                if (actions.isNotEmpty) ...[
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    child: actions.length <= 2
                        ? Row(
                            children: [
                              for (var i = 0; i < actions.length; i++) ...[
                                if (i > 0) const SizedBox(width: 10),
                                Expanded(child: actions[i]),
                              ],
                            ],
                          )
                        : Wrap(spacing: 10, runSpacing: 10, children: actions),
                  ),
                ],
              ],
            ),
          ),
        );
      },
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

/// Shared modal form sheet frame for Add/Edit clinical entities with a pinned
/// header, scrollable body, and sticky footer action bar.
class HospitalFormSheetScaffold extends StatelessWidget {
  const HospitalFormSheetScaffold({
    required this.title,
    required this.icon,
    required this.body,
    required this.submitLabel,
    required this.onSubmit,
    super.key,
    this.subtitle,
    this.isSubmitting = false,
    this.heightFactor,
    this.accentColor,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget body;
  final String submitLabel;
  final VoidCallback? onSubmit;
  final bool isSubmitting;
  final double? heightFactor;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final sheetColor = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final tone = accentColor ?? scheme.primary;
    final maxH = MediaQuery.sizeOf(context).height * (heightFactor ?? 0.88);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: sheetColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: pureDark
                ? const Border(
                    top: BorderSide(color: AppTheme.pureDarkBorderColor),
                  )
                : null,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: tone.withValues(alpha: isDark ? 0.18 : 0.12),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: tone.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Icon(
                          icon,
                          color: isDark
                              ? Color.lerp(tone, Colors.white, 0.25)
                              : tone,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                              ),
                            ),
                            if (subtitle != null && subtitle!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        icon: Icon(
                          Icons.close_rounded,
                          color: scheme.onSurfaceVariant,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: 0.8,
                  color: borderColor.withValues(alpha: 0.7),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    child: body,
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: 0.8,
                  color: borderColor.withValues(alpha: 0.7),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: isSubmitting ? null : onSubmit,
                          child: isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  submitLabel,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact section heading for multi-group modal forms.
class HospitalFormSectionHeader extends StatelessWidget {
  const HospitalFormSectionHeader({
    required this.title,
    required this.icon,
    super.key,
    this.topPadding = 4,
  });

  final String title;
  final IconData icon;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.only(top: topPadding, bottom: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, size: 14, color: scheme.primary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Consistent Pure Dark / Dark / Light input decoration for modal form sheets.
InputDecoration hospitalFormDecoration(
  BuildContext context, {
  String? labelText,
  String? hintText,
  String? helperText,
  IconData? prefixIcon,
  Widget? suffixIcon,
}) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  final isDark = theme.brightness == Brightness.dark;
  final pureDark =
      (Get.isRegistered<ThemeController>() &&
          Get.find<ThemeController>().isPureDark) ||
      theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
  final borderColor = pureDark
      ? AppTheme.pureDarkBorderColor
      : scheme.outlineVariant;
  final fillColor = pureDark
      ? AppTheme.pureDarkContainerHigh
      : (isDark
            ? scheme.surfaceContainerHighest.withValues(alpha: 0.5)
            : AppTheme.lightThemeBackgroundColor.withValues(alpha: 0.6));

  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    helperText: helperText,
    isDense: true,
    prefixIcon: prefixIcon != null
        ? Icon(prefixIcon, size: 18, color: scheme.onSurfaceVariant)
        : null,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: fillColor,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: borderColor),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: borderColor),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: scheme.primary, width: 1.5),
    ),
  );
}
