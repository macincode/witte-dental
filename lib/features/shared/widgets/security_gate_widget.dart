import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/services/security_service.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';

class SecurityGateWidget extends StatelessWidget {
  const SecurityGateWidget({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<SecurityService>()) {
      return child;
    }

    final security = Get.find<SecurityService>();

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => security.recordUserActivity(),
      onPointerMove: (_) => security.recordUserActivity(),
      child: Stack(
        children: [
          child,
          Obx(() {
            if (!security.isLocked) {
              return const SizedBox.shrink();
            }
            return _BiometricLockOverlay(security: security);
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
