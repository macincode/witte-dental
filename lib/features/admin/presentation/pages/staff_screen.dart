import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_staff_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/staff_list_management.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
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

    return NetworkAwareWidget(
      child: Scaffold(
        drawer: const RoleBasedDrawer(),
        appBar: AppBar(
          backgroundColor: cardColor,
          surfaceTintColor: Colors.transparent,
          leadingWidth: AppLogoDrawerButton.barLeadingWidth,
          titleSpacing: AppLogoDrawerButton.barTitleSpacing,
          leading: AppLogoDrawerButton.auto(context),
          title: const Text('Staff'),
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
              tooltip: 'Full Staff Directory',
              isAccent: true,
              onPressed: () {
                HapticUtils.light();
                Get.toNamed(AppConstants.staffListManagement);
              },
            ),
            // Preserved Refresh action for reuse:
            // const SizedBox(width: 8),
            // AppBarActionButton(
            //   icon: Icons.refresh_rounded,
            //   tooltip: 'Refresh',
            //   onPressed: () {
            //     HapticUtils.light();
            //     _load();
            //   },
            // ),
            const SizedBox(width: 12),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(16),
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
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        HapticUtils.light();
                        AddStaffHelper.addStaffSheet(context);
                      },
                      icon: const Icon(Icons.person_add_rounded, size: 18),
                      label: const Text('Add Staff'),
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
                        Get.toNamed(AppConstants.staffListManagement);
                      },
                      icon: const Icon(Icons.list_rounded, size: 18),
                      label: const Text('View All'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Obx(() {
                final list = _staffController.adminStaffList;
                final activeCount = list.where((s) => s['status'] == 1).length;
                final inactiveCount = list.length - activeCount;
                final catCount = _staffController.staffCategories.length;
                final preview = list.take(5).toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DashboardCard.buildCountGrid([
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
                    ]),
                    const SizedBox(height: 18),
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
                                _openStaffDetail(s);
                              },
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              leading: Container(
                                width: 44,
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  initial,
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              title: Text(
                                name.isNotEmpty ? name : 'Staff Member',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  '$cat • ${s['phone'] ?? 'No phone'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              trailing: HospitalStatusBadge(
                                label: isActive ? 'Active' : 'Inactive',
                                color: isActive
                                    ? AppTheme.successColor
                                    : AppTheme.warningColor,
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
