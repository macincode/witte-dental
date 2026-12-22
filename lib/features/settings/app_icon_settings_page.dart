import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/app_icon_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../shared/widgets/network_aware_widget.dart';
import '../shared/widgets/theme_aware_app_bar.dart';

class AppIconSettingsPage extends StatelessWidget {
  const AppIconSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final iconController = Get.put(AppIconController());

    return NetworkAwareWidget(
      child: Scaffold(
        appBar: ThemeAwareAppBar(title: 'app_icon_settings'.tr),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'choose_app_icon'.tr,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'icon_selection_desc'.tr,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1.4,
                  ),
                  itemCount: iconController.availableIcons.length,
                  itemBuilder: (context, index) {
                    final icon = iconController.availableIcons[index];

                    return Obx(() {
                      final isSelected = iconController.currentIcon == icon.id;
                      final theme = Theme.of(context);
                      final scheme = theme.colorScheme;
                      final pureDark =
                          theme.scaffoldBackgroundColor ==
                          AppTheme.pureDarkBackgroundColor;
                      final cardColor = pureDark
                          ? AppTheme.pureDarkSurfaceColor
                          : scheme.surface;
                      final borderColor = pureDark
                          ? AppTheme.pureDarkBorderColor
                          : scheme.outlineVariant;

                      return Material(
                        color: cardColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: isSelected ? scheme.primary : borderColor,
                            width: isSelected ? 1.6 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            HapticUtils.selection();
                            _changeIcon(context, iconController, icon.id);
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? scheme.primary
                                        : scheme.primary.withValues(
                                            alpha: 0.12,
                                          ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.local_hospital_rounded,
                                    size: 22,
                                    color: isSelected
                                        ? scheme.onPrimary
                                        : scheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Flexible(
                                  child: Text(
                                    icon.name,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isSelected)
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.primary,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'active'.tr,
                                      style: TextStyle(
                                        color: scheme.onPrimary,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    });
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _changeIcon(
    BuildContext context,
    AppIconController controller,
    String iconId,
  ) async {
    final success = await controller.changeAppIcon(iconId);
    if (!context.mounted) return;

    if (!success) {
      Get.snackbar(
        'note'.tr,
        'icon_change_note'.tr,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        colorText: Theme.of(context).colorScheme.onSurfaceVariant,
      );
    }
  }
}
