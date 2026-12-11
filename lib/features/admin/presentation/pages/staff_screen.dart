import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_staff_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/staff_list_management.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';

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
    _load();
  }

  Future<void> _load() => Future.wait([
    _staffController.getStaffListData(),
    _staffController.loadStaffCategories(),
  ]);

  void _openStaffDetail(Map<String, dynamic> s) {
    final name = (s['name'] ?? '${s['first_name'] ?? ''} ${s['surname'] ?? ''}')
        .toString()
        .trim();
    final isActive = s['status'] == 1;

    HospitalDetailSheet.show(
      context,
      title: name.isNotEmpty ? name : 'Staff Member',
      subtitle: (s['staff_category'] ?? 'Staff').toString(),
      badge: isActive ? 'Active' : 'Inactive',
      icon: Icons.badge_rounded,
      fields: [
        HospitalDetailField(
          label: 'Employee Number',
          value: (s['employee_number'] ?? 'N/A').toString(),
          icon: Icons.confirmation_number_outlined,
        ),
        HospitalDetailField(
          label: 'Mobile Number',
          value: (s['phone'] ?? '').toString(),
          icon: Icons.phone_rounded,
        ),
        HospitalDetailField(
          label: 'Email Address',
          value: (s['email'] ?? '').toString(),
          icon: Icons.email_outlined,
        ),
        HospitalDetailField(
          label: 'Qualification',
          value: (s['qualification'] ?? '').toString(),
          icon: Icons.school_outlined,
        ),
        HospitalDetailField(
          label: 'Aadhar Number',
          value: (s['aadhar_number'] ?? '').toString(),
          icon: Icons.credit_card_outlined,
        ),
      ],
      actions: [
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            Get.toNamed(AppConstants.staffListManagement);
          },
          icon: const Icon(Icons.list_alt_rounded, size: 18),
          label: const Text('Open Staff Roster'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return NetworkAwareWidget(
      child: Scaffold(
        drawer: const RoleBasedDrawer(),
        appBar: AppBar(
          leading: AppLogoDrawerButton.auto(context),
          title: const Text('Staff'),
          actions: [
            const HospitalThemeAction(),
            IconButton(
              icon: const Icon(Icons.list_alt_rounded),
              tooltip: 'Full Staff Directory',
              onPressed: () => Get.toNamed(AppConstants.staffListManagement),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _load,
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              DashboardCard.buildHeaderCard(
                context,
                'Staff Management',
                'Assign RBAC staff categories, credentials, and branch roles',
                actionButton: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => AddStaffHelper.addStaffSheet(context),
                      icon: const Icon(Icons.person_add_rounded, size: 18),
                      label: const Text('Add Staff'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: () =>
                          Get.toNamed(AppConstants.staffListManagement),
                      icon: const Icon(Icons.list_rounded, size: 18),
                      label: const Text('View All'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Obx(() {
                final list = _staffController.adminStaffList;
                final activeCount = list.where((s) => s['status'] == 1).length;
                final inactiveCount = list.length - activeCount;
                final catCount = _staffController.staffCategories.length;
                final preview = list.take(5).toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 1.05,
                      children: [
                        DashboardCard(
                          title: 'Total Staff',
                          icon: Icons.groups_rounded,
                          count: '${list.length}',
                          onTap: () => Get.toNamed(
                            AppConstants.staffListManagement,
                            arguments: const {'title': 'Staff List'},
                          ),
                        ),
                        DashboardCard(
                          title: 'Active Staff',
                          icon: Icons.verified_user_rounded,
                          count: '$activeCount',
                          accentColor: AppTheme.successColor,
                          onTap: () => Get.toNamed(
                            AppConstants.staffListManagement,
                            arguments: const {
                              'statusFilter': 1,
                              'title': 'Active Staff',
                            },
                          ),
                        ),
                        DashboardCard(
                          title: 'Inactive',
                          icon: Icons.person_off_rounded,
                          count: '$inactiveCount',
                          accentColor: AppTheme.warningColor,
                          onTap: () => Get.toNamed(
                            AppConstants.staffListManagement,
                            arguments: const {
                              'statusFilter': 0,
                              'title': 'Inactive Staff',
                            },
                          ),
                        ),
                        DashboardCard(
                          title: 'Role Categories',
                          icon: Icons.category_rounded,
                          count: '$catCount',
                          accentColor: AppTheme.tealAccent,
                          onTap: () => Get.toNamed(
                            AppConstants.staffListManagement,
                            arguments: const {
                              'showCategories': true,
                              'title': 'Staff by Role Category',
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    HospitalSectionHeader(
                      title: 'Staff Roster',
                      subtitle: 'Tap any member to inspect category & contact',
                      actionLabel: 'View All',
                      onAction: () =>
                          Get.toNamed(AppConstants.staffListManagement),
                    ),
                    const SizedBox(height: 10),
                    if (_staffController.isLoading.value && list.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (preview.isEmpty)
                      const HospitalEmptyState(
                        icon: Icons.badge_outlined,
                        title: 'No staff members found',
                      )
                    else
                      ...preview.map((raw) {
                        final s = Map<String, dynamic>.from(raw as Map);
                        final name =
                            (s['name'] ??
                                    '${s['first_name'] ?? ''} ${s['surname'] ?? ''}')
                                .toString()
                                .trim();
                        final cat = (s['staff_category'] ?? 'Staff').toString();
                        final isActive = s['status'] == 1;
                        final initial = name.isNotEmpty
                            ? name[0].toUpperCase()
                            : 'S';

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              onTap: () => _openStaffDetail(s),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              leading: CircleAvatar(
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: 0.12),
                                child: Text(
                                  initial,
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              title: Text(
                                name.isNotEmpty ? name : 'Staff Member',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '$cat • ${s['phone'] ?? 'No phone'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: HospitalStatusBadge(
                                label: isActive ? 'Active' : 'Inactive',
                              ),
                            ),
                          ),
                        );
                      }),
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
