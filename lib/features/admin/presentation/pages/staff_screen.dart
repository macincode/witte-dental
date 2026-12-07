import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_staff_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/staffList_management.dart';

import '../../../shared/widgets/network_aware_widget.dart';

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  final AdminStaffController _staffController = Get.put(AdminStaffController());

  @override
  void initState() {
    super.initState();
    _staffController
      ..getStaffListData()
      ..loadStaffCategories();
  }

  @override
  Widget build(BuildContext context) {
    return NetworkAwareWidget(
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Staff'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _staffController.getStaffListData,
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _staffController.getStaffListData,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              DashboardCard.buildHeaderCard(
                context,
                'Staff Management',
                'Manage and track all staff members',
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
                      AddStaffHelper.addStaffSheet(context);
                    },
                    icon: const Icon(Icons.person_add, size: 18),
                    label: const Text('Add Staff'),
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
              Obx(() {
                final list = _staffController.adminStaffList;
                final activeCount = list.where((s) => s['status'] == 1).length;
                final inactiveCount = list.length - activeCount;
                final catCount = _staffController.staffCategories.length;

                return GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  children: [
                    DashboardCard(
                      title: 'Total Staff',
                      icon: Icons.group,
                      count: '${list.length}',
                      onTap: () {
                        Get.toNamed(AppConstants.staffListManagement);
                      },
                    ),
                    DashboardCard(
                      title: 'Active Staff',
                      icon: Icons.person_pin,
                      count: '$activeCount',
                      onTap: () {
                        Get.toNamed(AppConstants.staffListManagement);
                      },
                    ),
                    DashboardCard(
                      title: 'Inactive Staff',
                      icon: Icons.person_off,
                      count: '$inactiveCount',
                    ),
                    DashboardCard(
                      title: 'Categories',
                      icon: Icons.category,
                      count: '$catCount',
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
