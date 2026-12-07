import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/pharmacyList_management.dart';
import 'package:witte_dental_pms/features/pharmacy/data/api/pharmacy_api_service.dart';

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

  @override
  Widget build(BuildContext context) {
    final activeCount = _medicines.where((m) => m['status'] != 0).length;

    return NetworkAwareWidget(
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Pharmacy'),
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
                'Pharmacy Management',
                'Manage and track all medicines and pharmacy inventory',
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
                      AddPharmacyHelper.addPharmacySheet(
                        context,
                        onSaved: _loadData,
                      );
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Medicine'),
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
                      title: 'Total Medicines',
                      icon: Icons.medication,
                      count: '${_medicines.length}',
                      onTap: () =>
                          Get.toNamed(AppConstants.pharmacyListManagement),
                    ),
                    DashboardCard(
                      title: 'Active Stock',
                      icon: Icons.check_circle,
                      count: '$activeCount',
                      onTap: () =>
                          Get.toNamed(AppConstants.pharmacyListManagement),
                    ),
                    DashboardCard(
                      title: 'Categories',
                      icon: Icons.category,
                      count: '${_categories.length}',
                      onTap: () =>
                          Get.toNamed(AppConstants.pharmacyListManagement),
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
