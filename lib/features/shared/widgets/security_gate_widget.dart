import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/services/app_config.dart' as cfg;
import 'package:witte_dental_pms/core/services/security_service.dart';
import 'package:witte_dental_pms/core/services/version_check_service.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/network_status_banner.dart';

class SecurityGateWidget extends StatelessWidget {
  const SecurityGateWidget({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<SecurityService>()) {
      return child;
    }

    final security = Get.find<SecurityService>();
    final hasVersionService = Get.isRegistered<VersionCheckService>();
    final versionService = hasVersionService
        ? Get.find<VersionCheckService>()
        : null;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => security.recordUserActivity(),
      onPointerMove: (_) => security.recordUserActivity(),
      child: Stack(
        children: [
          NetworkBannerHost(child: child),
          Obx(() {
            if (versionService != null && versionService.isBlocked) {
              return _ForceUpdateOverlay(versionService: versionService);
            }
            if (security.isLocked) {
              return _BiometricLockOverlay(security: security);
            }
            if (security.isAppInBackground) {
              return const _AppSwitcherPrivacyOverlay();
            }
            return const SizedBox.shrink();
          }),
        ],
      ),
    );
  }
}

class _BiometricLockOverlay extends StatelessWidget {
  const _BiometricLockOverlay({required this.security});

  final SecurityService security;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryBlue = Color(0xFF145BD9);

    return ColoredBox(
      color: isDark ? const Color(0xFF0A0C10) : const Color(0xFFF6F7F8),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: primaryBlue.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.fingerprint_rounded,
                          size: 48,
                          color: primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Witte Dental Locked',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Verify your identity to access patient and clinic records.',
                        style: Theme.of(context).textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: security.isAuthenticating
                              ? null
                              : security.authenticateToUnlock,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryBlue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.lock_open_rounded),
                          label: Text(
                            security.isAuthenticating
                                ? 'Authenticating...'
                                : 'Unlock with Biometrics',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: () {
                          security.unlockAfterFreshLogin();
                          Get.find<AuthController>().logout();
                        },
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Sign Out Instead'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppSwitcherPrivacyOverlay extends StatelessWidget {
  const _AppSwitcherPrivacyOverlay();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryBlue = Color(0xFF145BD9);

    return Positioned.fill(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: ColoredBox(
          color: (isDark ? const Color(0xFF0A0C10) : const Color(0xFFF6F7F8))
              .withValues(alpha: 0.92),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: primaryBlue.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.privacy_tip_rounded,
                    size: 52,
                    color: primaryBlue,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Witte Dental PMS',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Screen masked for patient privacy',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ForceUpdateOverlay extends StatelessWidget {
  const _ForceUpdateOverlay({required this.versionService});

  final VersionCheckService versionService;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final isMaint = versionService.maintenanceMode.value;

    return PopScope(
      canPop: false,
      child: ColoredBox(
        color: isDark ? const Color(0xFF0A0C10) : const Color(0xFFF6F7F8),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(26),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isMaint
                                ? Icons.engineering_rounded
                                : Icons.system_update_rounded,
                            size: 48,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          versionService.gateTitle.value,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          versionService.gateMessage.value,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (!isMaint) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Installed: v${cfg.AppConfig.version} • Required: v${versionService.minVersion.value}',
                            style: Theme.of(context).textTheme.labelSmall,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 22),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: versionService.launchStoreUpdate,
                              icon: const Icon(Icons.download_rounded),
                              label: const Text('Update Now'),
                            ),
                          ),
                        ] else
                          const SizedBox(height: 20),
                        const SizedBox(height: 8),
                        Obx(
                          () => TextButton.icon(
                            onPressed: versionService.isChecking.value
                                ? null
                                : () {
                                    HapticUtils.selection();
                                    versionService.checkForUpdate(
                                      silent: false,
                                    );
                                  },
                            icon: versionService.isChecking.value
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Check Again'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
