import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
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
    final activeCount = _medicines.where((m) => m['status'] != 0).length;
    final preview = _medicines.take(5).toList();

    return NetworkAwareWidget(
      child: Scaffold(
        drawer: const RoleBasedDrawer(),
        appBar: AppBar(
          leadingWidth: AppLogoDrawerButton.barLeadingWidth,
          titleSpacing: AppLogoDrawerButton.barTitleSpacing,
          leading: AppLogoDrawerButton.auto(context),
          title: const Text('Pharmacy'),
          actions: [
            const HospitalThemeAction(),
            IconButton(
              icon: const Icon(Icons.list_alt_rounded),
              tooltip: 'Full Medicines List',
              onPressed: () => Get.toNamed(AppConstants.pharmacyListManagement),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadData,
            ),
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
                      onPressed: () => AddPharmacyHelper.addPharmacySheet(
                        context,
                        onSaved: _loadData,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Medicine'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: () =>
                          Get.toNamed(AppConstants.pharmacyListManagement),
                      icon: const Icon(Icons.list_rounded, size: 18),
                      label: const Text('View All'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: () => Get.to(
                        () => const LoyaltyMembershipScreen(initialTab: 2),
                      ),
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
                      child: Card(
                        child: ListTile(
                          onTap: () => _openDetail(item),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.12),
                            child: Icon(
                              Icons.medication_rounded,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          title: Text(
                            (item['name'] ?? 'Medicine').toString(),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${item['category_name'] ?? 'General'} • ₹${item['price'] ?? 0} • Stock: ${item['available_stock'] ?? item['stock'] ?? 0}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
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
