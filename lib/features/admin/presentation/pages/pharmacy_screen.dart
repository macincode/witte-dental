import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/pharmacy_list_management.dart';
import 'package:witte_dental_pms/features/pharmacy/data/api/pharmacy_api_service.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/loyalty_membership_screen.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

import '../../../shared/widgets/network_aware_widget.dart';

class PharmacyScreen extends StatefulWidget {
  const PharmacyScreen({super.key});

  @override
  State<PharmacyScreen> createState() => _PharmacyScreenState();
}

class _PharmacyScreenState extends State<PharmacyScreen> {
  late final PharmacyApiService _api;
  List<dynamic> _medicines = [];
  List<dynamic> _categories = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _api = PharmacyApiService(Get.find<ApiServices>());
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _api.getPharmacyList(),
        _api.getPharmacyCategories(),
      ]);
      if (mounted) {
        setState(() {
          _medicines = results[0];
          _categories = results[1];
        });
      }
    } catch (_) {
      // Handled gracefully
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openDetail(Map<String, dynamic> item) {
    final isActive = item['status'] != 0;
    HospitalDetailSheet.show(
      context,
      title: (item['name'] ?? 'Medicine').toString(),
      subtitle: (item['category_name'] ?? 'General Pharmacy').toString(),
      badge: isActive ? 'Active' : 'Inactive',
      icon: Icons.local_pharmacy_rounded,
      fields: [
        HospitalDetailField(
          label: 'Unit Price',
          value: '₹${item['price'] ?? 0}',
          icon: Icons.payments_outlined,
        ),
        HospitalDetailField(
          label: 'Available Stock',
          value: (item['available_stock'] ?? item['stock'] ?? 'N/A').toString(),
          icon: Icons.inventory_2_outlined,
        ),
        HospitalDetailField(
          label: 'Category',
          value: (item['category_name'] ?? 'General').toString(),
          icon: Icons.category_outlined,
        ),
      ],
      actions: [
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            AddPharmacyHelper.addPharmacySheet(
              context,
              itemData: item,
              onSaved: _loadData,
            );
          },
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('Edit Medicine'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final activeCount = _medicines.where((m) => m['status'] != 0).length;
    final preview = _medicines.take(5).toList();

    return NetworkAwareWidget(
      child: Scaffold(
        drawer: const RoleBasedDrawer(),
        appBar: AppBar(
          backgroundColor: cardColor,
          surfaceTintColor: Colors.transparent,
          leadingWidth: AppLogoDrawerButton.barLeadingWidth,
          titleSpacing: AppLogoDrawerButton.barTitleSpacing,
          leading: AppLogoDrawerButton.auto(context),
          title: const Text('Pharmacy'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(
              height: 1,
              thickness: 0.8,
              color: borderColor.withValues(alpha: 0.65),
            ),
          ),
          actions: [
            AppBarActionButton(
              icon: Icons.list_alt_rounded,
              tooltip: 'Full Medicines List',
              isAccent: true,
              onPressed: () {
                HapticUtils.light();
                Get.toNamed(AppConstants.pharmacyListManagement);
              },
            ),
            // Preserved Refresh action for reuse:
            // const SizedBox(width: 8),
            // AppBarActionButton(
            //   icon: Icons.refresh_rounded,
            //   tooltip: 'Refresh',
            //   onPressed: () {
            //     HapticUtils.light();
            //     _loadData();
            //   },
            // ),
            const SizedBox(width: 12),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _loadData,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DashboardCard.buildHeaderCard(
                context,
                'Pharmacy Management',
                'Manage formulary, medicine pricing, and pharmacy stock',
                actionButton: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        HapticUtils.light();
                        AddPharmacyHelper.addPharmacySheet(
                          context,
                          onSaved: _loadData,
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Medicine'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        HapticUtils.light();
                        Get.toNamed(AppConstants.pharmacyListManagement);
                      },
                      icon: const Icon(Icons.list_rounded, size: 18),
                      label: const Text('View All'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        HapticUtils.light();
                        Get.to(
                          () => const LoyaltyMembershipScreen(initialTab: 1),
                        );
                      },
                      icon: const Icon(Icons.autorenew_rounded, size: 18),
                      label: const Text('Refill Queue'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                DashboardCard.buildCountGrid([
                  DashboardCard(
                    title: 'Total Medicines',
                    icon: Icons.medication_rounded,
                    count: '${_medicines.length}',
                    onTap: () =>
                        Get.toNamed(AppConstants.pharmacyListManagement),
                  ),
                  DashboardCard(
                    title: 'Active Stock',
                    icon: Icons.check_circle_rounded,
                    count: '$activeCount',
                    accentColor: AppTheme.successColor,
                    onTap: () =>
                        Get.toNamed(AppConstants.pharmacyListManagement),
                  ),
                  DashboardCard(
                    title: 'Categories',
                    icon: Icons.category_rounded,
                    count: '${_categories.length}',
                    accentColor: AppTheme.tealAccent,
                    onTap: () =>
                        Get.toNamed(AppConstants.pharmacyListManagement),
                  ),
                ]),
                const SizedBox(height: 18),
                HospitalSectionHeader(
                  title: 'Pharmacy Formulary',
                  subtitle: 'Tap any medicine to view pricing & edit',
                  actionLabel: 'View All',
                  onAction: () =>
                      Get.toNamed(AppConstants.pharmacyListManagement),
                ),
                const SizedBox(height: 10),
                if (preview.isEmpty)
                  const HospitalEmptyState(
                    icon: Icons.medication_outlined,
                    title: 'No medicines added yet',
                  )
                else
                  ...preview.map((raw) {
                    final item = Map<String, dynamic>.from(raw as Map);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: cardColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: borderColor),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          onTap: () {
                            HapticUtils.light();
                            _openDetail(item);
                          },
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          leading: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.medication_rounded,
                              color: scheme.primary,
                              size: 21,
                            ),
                          ),
                          title: Text(
                            (item['name'] ?? 'Medicine').toString(),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '${item['category_name'] ?? 'General'} • ₹${item['price'] ?? 0} • Stock: ${item['available_stock'] ?? item['stock'] ?? 0}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
