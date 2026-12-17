import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/controllers/network_controller.dart';
import 'package:witte_dental_pms/core/services/offline_sync_service.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';

/// Wraps the app root to show a non-intrusive top status banner whenever the
/// device is offline, experiencing degraded connectivity, or syncing queued
/// mutations. Consumes top safe-area padding cleanly when visible.
class NetworkBannerHost extends StatelessWidget {
  const NetworkBannerHost({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hasNetwork = Get.isRegistered<NetworkController>();
    final hasSync = Get.isRegistered<OfflineSyncService>();
    if (!hasNetwork && !hasSync) {
      return child;
    }

    return Obx(() {
      final network = hasNetwork ? Get.find<NetworkController>() : null;
      final sync = hasSync ? Get.find<OfflineSyncService>() : null;

      final isConnected = network?.isConnected ?? true;
      final isDegraded = network?.isDegraded ?? false;
      final pending = sync?.pendingCount.value ?? 0;
      final isSyncing = sync?.isSyncing.value ?? false;

      final showBanner = !isConnected || isDegraded || pending > 0 || isSyncing;

      Widget? banner;
      if (showBanner) {
        late final Color bgColor;
        late final Color fgColor;
        late final IconData icon;
        late final String text;
        late final Widget trailing;

        if (!isConnected) {
          bgColor = const Color(0xFFB45309);
          fgColor = Colors.white;
          icon = Icons.cloud_off_rounded;
          text = pending > 0
              ? 'Offline mode • $pending change${pending == 1 ? '' : 's'} queued'
              : 'Offline mode • Working with cached data';
          trailing = _BannerAction(
            label: 'Retry',
            color: fgColor,
            onTap: () {
              HapticUtils.selection();
              network?.checkConnection();
            },
          );
        } else if (isSyncing) {
          bgColor = const Color(0xFF145BD9);
          fgColor = Colors.white;
          icon = Icons.sync_rounded;
          text =
              'Syncing $pending offline change${pending == 1 ? '' : 's'}...';
          trailing = SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fgColor),
            ),
          );
        } else if (pending > 0) {
          bgColor = const Color(0xFF0F766E);
          fgColor = Colors.white;
          icon = Icons.cloud_upload_outlined;
          text = '$pending change${pending == 1 ? '' : 's'} awaiting sync';
          trailing = _BannerAction(
            label: 'Sync Now',
            color: fgColor,
            onTap: () {
              HapticUtils.medium();
              sync?.syncPendingMutations(force: true);
            },
          );
        } else {
          bgColor = const Color(0xFFD97706);
          fgColor = Colors.white;
          icon = Icons.network_check_rounded;
          text = 'Slow or unstable connection';
          trailing = _BannerAction(
            label: 'Check',
            color: fgColor,
            onTap: () {
              HapticUtils.selection();
              network?.checkConnection();
            },
          );
        }

        banner = Material(
          color: bgColor,
          child: SafeArea(
            bottom: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: fgColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fgColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  trailing,
                ],
              ),
            ),
          ),
        );
      }

      // Always keep the same Column -> Expanded ancestor structure so toggling
      // the banner never unmounts child routes or dismisses the keyboard.
      return Column(
        children: [
          ?banner,
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: showBanner,
              child: child,
            ),
          ),
        ],
      );
    });
  }
}

class _BannerAction extends StatelessWidget {
  const _BannerAction({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.7)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
