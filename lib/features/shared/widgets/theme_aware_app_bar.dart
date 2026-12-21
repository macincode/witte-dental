import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/controllers/theme_controller.dart';
import '../../../core/services/notification_badge_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import 'role_based_drawer.dart';

class ThemeAwareAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ThemeAwareAppBar({
    required this.title,
    super.key,
    this.subtitle,
    this.leading,
    this.actions,
    this.showThemeToggle = false,
    this.showDrawerLogo = false,
    this.onOpenDrawer,
    this.centerTitle,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget>? actions;
  final bool showThemeToggle;
  final bool showDrawerLogo;
  final VoidCallback? onOpenDrawer;
  final bool? centerTitle;

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPureDark(context);

    final resolvedLeading =
        leading ??
        (showDrawerLogo
            ? AppLogoDrawerButton.auto(context, onPressed: onOpenDrawer)
            : null);

    return AppBar(
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : scheme.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: centerTitle,
      leadingWidth: showDrawerLogo && leading == null
          ? AppLogoDrawerButton.barLeadingWidth
          : null,
      titleSpacing: showDrawerLogo && leading == null
          ? AppLogoDrawerButton.barTitleSpacing
          : null,
      leading: resolvedLeading,
      title: subtitle != null && subtitle!.trim().isNotEmpty
          ? Column(
              crossAxisAlignment: centerTitle == true
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurface,
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            )
          : Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(
          height: 1,
          thickness: 0.8,
          color:
              (pureDark ? AppTheme.pureDarkBorderColor : scheme.outlineVariant)
                  .withValues(alpha: 0.65),
        ),
      ),
      actions: [
        if (showThemeToggle && Get.isRegistered<ThemeController>())
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Obx(() {
              final tc = Get.find<ThemeController>();
              final icon = switch (tc.currentThemeMode) {
                AppThemeMode.light => Icons.light_mode_rounded,
                AppThemeMode.dark => Icons.dark_mode_rounded,
                AppThemeMode.pureDark => Icons.contrast_rounded,
                AppThemeMode.system => Icons.brightness_auto_rounded,
              };
              return AppBarActionButton(
                tooltip: 'Switch theme',
                icon: icon,
                onPressed: () {
                  HapticUtils.selection();
                  tc.toggleTheme();
                },
              );
            }),
          ),
        ...?actions,
        if ((actions != null && actions!.isNotEmpty) ||
            (showThemeToggle && Get.isRegistered<ThemeController>()))
          const SizedBox(width: 10),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1);
}

/// Tonal notification inbox action button used across root navbar AppBars.
class AppBarNotificationButton extends StatelessWidget {
  const AppBarNotificationButton({this.onPressed, super.key});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    unawaited(NotificationBadgeService.ensureLoaded());
    final scheme = Theme.of(context).colorScheme;
    final isPureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
    final ringColor = isPureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surface;

    return Center(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: AppBarActionButton(
              tooltip: 'Notifications',
              icon: Icons.notifications_none_rounded,
              onPressed: () {
                HapticUtils.light();
                if (onPressed != null) {
                  onPressed!();
                } else {
                  final isSuperAdmin =
                      Get.isRegistered<AuthController>() &&
                      Get.find<AuthController>().isSuperAdmin;
                  Get.toNamed(
                    isSuperAdmin
                        ? AppConstants.superAdminNotifications
                        : AppConstants.notificationsRoute,
                  );
                }
              },
            ),
          ),
          Positioned(
            right: -4,
            top: -4,
            child: IgnorePointer(
              child: Obx(() {
                final count = NotificationBadgeService.unreadCount.value;
                if (count <= 0) return const SizedBox.shrink();
                return Container(
                  key: const ValueKey('appbar_notification_badge'),
                  constraints: const BoxConstraints(
                    minWidth: 17,
                    minHeight: 17,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4.5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.errorColor,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: ringColor, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.errorColor.withValues(alpha: 0.35),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tonal squircle AppBar action button for cohesive modern toolbars.
class AppBarActionButton extends StatelessWidget {
  const AppBarActionButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.isAccent = false,
    super.key,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final bool isAccent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isPureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;

    final button = Material(
      color: isAccent
          ? scheme.primary.withValues(alpha: isDark ? 0.20 : 0.12)
          : (isPureDark
                ? AppTheme.pureDarkContainerHigh
                : scheme.surfaceContainerHighest.withValues(
                    alpha: isDark ? 0.72 : 0.65,
                  )),
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onPressed,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isAccent
                  ? scheme.primary.withValues(alpha: 0.30)
                  : (isPureDark
                        ? AppTheme.pureDarkBorderColor
                        : scheme.outlineVariant.withValues(alpha: 0.85)),
            ),
          ),
          child: Icon(
            icon,
            size: 19,
            color: isAccent ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );

    if (tooltip == null || tooltip!.isEmpty) {
      return Center(child: button);
    }
    return Tooltip(
      message: tooltip,
      child: Center(child: button),
    );
  }
}
