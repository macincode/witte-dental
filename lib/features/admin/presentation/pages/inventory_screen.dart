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
    final isDark = theme.brightness == Brightness.dark;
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
                'Inventory',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Stock Levels & Clinical Supplies',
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
                    onTap: () => Get.toNamed(
                      AppConstants.inventoryListManagement,
                      arguments: const {
                        'stockFilter': 'low',
                        'title': 'Low Stock Items',
                      },
                    ),
                  ),
                  DashboardCard(
                    title: 'Out of Stock',
                    icon: Icons.remove_shopping_cart_rounded,
                    count: '$outOfStockCount',
                    accentColor: AppTheme.errorColor,
                    onTap: () => Get.toNamed(
                      AppConstants.inventoryListManagement,
                      arguments: const {
                        'stockFilter': 'out',
                        'title': 'Out of Stock Items',
                      },
                    ),
                  ),
                  DashboardCard(
                    title: 'Categories',
                    icon: Icons.category_rounded,
                    count: '${_categories.length}',
                    accentColor: AppTheme.tealAccent,
                    onTap: () => Get.toNamed(
                      AppConstants.inventoryListManagement,
                      arguments: const {'title': 'Inventory by Category'},
                    ),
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
                    return _buildInventoryPreviewCard(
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

  Widget _buildInventoryPreviewCard(
    BuildContext context,
    Map<String, dynamic> item, {
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final avail = _avail(item);
    final statusLabel = _stockLabel(avail);
    final statusTone = AppTheme.statusColor(statusLabel);
    final name = (item['material_name'] ?? 'Supply Item').toString().trim();
    final category = (item['category_name'] ?? 'Uncategorized')
        .toString()
        .trim();
    final make = (item['make'] ?? '').toString().trim();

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
                    color: statusTone.withValues(alpha: isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: statusTone.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Icon(
                    Icons.inventory_2_rounded,
                    color: isDark
                        ? Color.lerp(statusTone, Colors.white, 0.25)
                        : statusTone,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isNotEmpty ? name : 'Supply Item',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        make.isNotEmpty
                            ? '$category • $make'
                            : '$category • Avail: $avail units',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (make.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Available: $avail units',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isDark
                                ? Color.lerp(statusTone, Colors.white, 0.25)
                                : statusTone,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                HospitalStatusBadge(label: statusLabel, color: statusTone),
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
