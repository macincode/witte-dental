import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inventory_list_management.dart';
import 'package:witte_dental_pms/features/inventory/data/api/inventory_api_service.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

import '../../../shared/widgets/network_aware_widget.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  late final InventoryApiService _api;
  List<dynamic> _items = [];
  List<dynamic> _categories = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _api = InventoryApiService(Get.find<ApiServices>());
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _api.getInventoryList(),
        _api.getInventoryCategories(),
      ]);
      if (mounted) {
        setState(() {
          _items = results[0];
          _categories = results[1];
        });
      }
    } catch (_) {
      // Handled gracefully with empty state
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int _avail(dynamic item) =>
      int.tryParse(item['stock_available']?.toString() ?? '') ??
      ((int.tryParse(item['stock_in']?.toString() ?? '') ?? 0) -
          (int.tryParse(item['stock_out']?.toString() ?? '') ?? 0));

  String _stockLabel(int avail) {
    if (avail <= 0) return 'Out of Stock';
    if (avail <= 10) return 'Low Stock';
    return 'In Stock';
  }

  void _openDetail(Map<String, dynamic> item) {
    final avail = _avail(item);
    HospitalDetailSheet.show(
      context,
      title: (item['material_name'] ?? 'Supply Item').toString(),
      subtitle: (item['category_name'] ?? 'Uncategorized').toString(),
      badge: _stockLabel(avail),
      icon: Icons.inventory_2_rounded,
      fields: [
        HospitalDetailField(
          label: 'Make / Brand',
          value: (item['make'] ?? 'N/A').toString(),
          icon: Icons.precision_manufacturing_outlined,
        ),
        HospitalDetailField(
          label: 'Available Quantity',
          value: '$avail units',
          icon: Icons.inventory_rounded,
        ),
        HospitalDetailField(
          label: 'Stock In / Stock Out',
          value:
              'In: ${item['stock_in'] ?? 0}  •  Out: ${item['stock_out'] ?? 0}',
          icon: Icons.swap_vert_rounded,
        ),
        HospitalDetailField(
          label: 'Condition Status',
          value: (item['condition_status'] ?? 'Good').toString(),
          icon: Icons.verified_outlined,
        ),
      ],
      actions: [
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            AddInventoryHelper.addInventorySheet(
              context,
              itemData: item,
              onSaved: _loadData,
            );
          },
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('Update Stock'),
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
    final lowStockCount = _items.where((item) {
      final avail = _avail(item);
      return avail > 0 && avail <= 10;
    }).length;
    final outOfStockCount = _items.where((item) => _avail(item) <= 0).length;
    final preview = _items.take(5).toList();

    return NetworkAwareWidget(
      child: Scaffold(
        drawer: const RoleBasedDrawer(),
        appBar: AppBar(
          backgroundColor: cardColor,
          surfaceTintColor: Colors.transparent,
          leadingWidth: AppLogoDrawerButton.barLeadingWidth,
          titleSpacing: AppLogoDrawerButton.barTitleSpacing,
          leading: AppLogoDrawerButton.auto(context),
          title: const Text('Inventory'),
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
              tooltip: 'Full Inventory List',
              isAccent: true,
              onPressed: () {
                HapticUtils.light();
                Get.toNamed(AppConstants.inventoryListManagement);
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
                'Inventory Management',
                'Monitor consumables, equipment condition, and stock levels',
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
                        AddInventoryHelper.addInventorySheet(
                          context,
                          onSaved: _loadData,
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Items'),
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
                        Get.toNamed(AppConstants.inventoryListManagement);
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
                        Get.toNamed(AppConstants.supplyChainRoute);
                      },
                      icon: const Icon(Icons.local_shipping_rounded, size: 18),
                      label: const Text('FEFO & Transfers'),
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
                    title: 'Total Items',
                    icon: Icons.inventory_2_rounded,
                    count: '${_items.length}',
                    onTap: () =>
                        Get.toNamed(AppConstants.inventoryListManagement),
                  ),
                  DashboardCard(
                    title: 'Low Stock',
                    icon: Icons.warning_amber_rounded,
                    count: '$lowStockCount',
                    accentColor: AppTheme.warningColor,
                    onTap: () =>
                        Get.toNamed(AppConstants.inventoryListManagement),
                  ),
                  DashboardCard(
                    title: 'Out of Stock',
                    icon: Icons.remove_shopping_cart_rounded,
                    count: '$outOfStockCount',
                    accentColor: AppTheme.errorColor,
                    onTap: () =>
                        Get.toNamed(AppConstants.inventoryListManagement),
                  ),
                  DashboardCard(
                    title: 'Categories',
                    icon: Icons.category_rounded,
                    count: '${_categories.length}',
                    accentColor: AppTheme.tealAccent,
                    onTap: () =>
                        Get.toNamed(AppConstants.inventoryListManagement),
                  ),
                ]),
                const SizedBox(height: 18),
                HospitalSectionHeader(
                  title: 'Stock Overview',
                  subtitle: 'Tap an item to view details or update stock',
                  actionLabel: 'View All',
                  onAction: () =>
                      Get.toNamed(AppConstants.inventoryListManagement),
                ),
                const SizedBox(height: 10),
                if (preview.isEmpty)
                  const HospitalEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No inventory items yet',
                  )
                else
                  ...preview.map((raw) {
                    final item = Map<String, dynamic>.from(raw as Map);
                    final avail = _avail(item);
                    final badgeColor = avail <= 0
                        ? AppTheme.errorColor
                        : avail <= 10
                        ? AppTheme.warningColor
                        : AppTheme.successColor;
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
                              Icons.inventory_2_rounded,
                              color: scheme.primary,
                              size: 21,
                            ),
                          ),
                          title: Text(
                            (item['material_name'] ?? 'Item').toString(),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '${item['category_name'] ?? 'Uncategorized'} • Avail: $avail',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          trailing: HospitalStatusBadge(
                            label: _stockLabel(avail),
                            color: badgeColor,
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
