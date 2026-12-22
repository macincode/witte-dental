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
    final isDark = theme.brightness == Brightness.dark;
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
        drawer: RoleBasedDrawer.forScreen(context),
        appBar: AppBar(
          backgroundColor: cardColor,
          surfaceTintColor: Colors.transparent,
          leadingWidth: AppLogoDrawerButton.barLeadingWidth,
          titleSpacing: AppLogoDrawerButton.barTitleSpacing,
          leading: AppLogoDrawerButton.auto(context),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pharmacy',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Formulary, Unit Pricing & Stock',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(
              height: 1,
              thickness: 0.8,
              color: borderColor.withValues(alpha: 0.65),
            ),
          ),
          // Preserved Refresh action for reuse:
          // actions: [
          //   AppBarActionButton(
          //     icon: Icons.refresh_rounded,
          //     tooltip: 'Refresh',
          //     onPressed: () {
          //       HapticUtils.light();
          //       _loadData();
          //     },
          //   ),
          //   const SizedBox(width: 12),
          // ],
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
                    return _buildMedicinePreviewCard(
                      context,
                      item,
                      isDark: isDark,
                      pureDark: pureDark,
                    );
                  }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMedicinePreviewCard(
    BuildContext context,
    Map<String, dynamic> item, {
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final avail =
        int.tryParse(
          (item['available_stock'] ?? item['stock'] ?? 0).toString(),
        ) ??
        0;
    final stockLabel = avail <= 0
        ? 'Out of Stock'
        : (avail <= 10 ? 'Low Stock' : 'In Stock');
    final stockTone = AppTheme.statusColor(stockLabel);
    final name = (item['sub_name'] ?? item['name'] ?? 'Medicine')
        .toString()
        .trim();
    final category = (item['category_name'] ?? 'General').toString().trim();
    final price = (item['price'] ?? '0').toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.light();
            _openDetail(item);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: pureDark
                    ? AppTheme.pureDarkBorderColor
                    : scheme.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: stockTone.withValues(alpha: isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: stockTone.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Icon(
                    Icons.medication_rounded,
                    color: isDark
                        ? Color.lerp(stockTone, Colors.white, 0.25)
                        : stockTone,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isNotEmpty ? name : 'Medicine',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$category • ₹$price',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Available: $avail units',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: isDark
                              ? Color.lerp(stockTone, Colors.white, 0.25)
                              : stockTone,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                HospitalStatusBadge(label: stockLabel, color: stockTone),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
