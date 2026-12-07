import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inventoryList_management.dart';
import 'package:witte_dental_pms/features/inventory/data/api/inventory_api_service.dart';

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

  @override
  Widget build(BuildContext context) {
    final lowStockCount = _items.where((item) {
      final avail =
          int.tryParse(item['stock_available']?.toString() ?? '') ??
          ((int.tryParse(item['stock_in']?.toString() ?? '') ?? 0) -
              (int.tryParse(item['stock_out']?.toString() ?? '') ?? 0));
      return avail > 0 && avail <= 10;
    }).length;
    final outOfStockCount = _items.where((item) {
      final avail =
          int.tryParse(item['stock_available']?.toString() ?? '') ??
          ((int.tryParse(item['stock_in']?.toString() ?? '') ?? 0) -
              (int.tryParse(item['stock_out']?.toString() ?? '') ?? 0));
      return avail <= 0;
    }).length;

    return NetworkAwareWidget(
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Inventory'),
          actions: [
            IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _loadData,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              DashboardCard.buildHeaderCard(
                context,
                'Inventory Management',
                'Manage and track all equipment and supplies',
                actionButton: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Theme.of(context).colorScheme.secondary,
                        Theme.of(context).colorScheme.primary,
                      ],
                      begin: Alignment.bottomLeft,
                      end: Alignment.topRight,
                    ),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: () {
                      AddInventoryHelper.addInventorySheet(
                        context,
                        onSaved: _loadData,
                      );
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Items'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  children: [
                    DashboardCard(
                      title: 'Total Items',
                      icon: Icons.inventory_2,
                      count: '${_items.length}',
                      onTap: () =>
                          Get.toNamed(AppConstants.inventoryListManagement),
                    ),
                    DashboardCard(
                      title: 'Low Stock',
                      icon: Icons.warning_amber_rounded,
                      count: '$lowStockCount',
                      onTap: () =>
                          Get.toNamed(AppConstants.inventoryListManagement),
                    ),
                    DashboardCard(
                      title: 'Out of Stock',
                      icon: Icons.remove_shopping_cart,
                      count: '$outOfStockCount',
                      onTap: () =>
                          Get.toNamed(AppConstants.inventoryListManagement),
                    ),
                    DashboardCard(
                      title: 'Categories',
                      icon: Icons.category,
                      count: '${_categories.length}',
                      onTap: () =>
                          Get.toNamed(AppConstants.inventoryListManagement),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
