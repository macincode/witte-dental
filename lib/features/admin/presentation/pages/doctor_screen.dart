import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/core/utils/treatment_formatter.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_doctor_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/doctor_list_management.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

import '../../../shared/widgets/network_aware_widget.dart';

class DoctorScreen extends StatefulWidget {
  const DoctorScreen({super.key});

  @override
  State<DoctorScreen> createState() => _DoctorScreenState();
}

class _DoctorScreenState extends State<DoctorScreen> {
  final AdminDoctorController _doctorController = Get.put(
    AdminDoctorController(),
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => Future.wait([
    _doctorController.getDoctorListData(),
    _doctorController.loadDepartments(),
  ]);

  void _openDoctorDetail(Map<String, dynamic> d) {
    final name = formatDoctorName(
      d['name'] ?? '${d['first_name'] ?? ''} ${d['surname'] ?? ''}',
    );
    final isActive = d['status'] == 1;

    HospitalDetailSheet.show(
      context,
      title: name,
      subtitle: (d['department_name'] ?? 'General Dentistry').toString(),
      badge: isActive ? 'Active' : 'Inactive',
      icon: Icons.medical_services_rounded,
      fields: [
        HospitalDetailField(
          label: 'Employee Number',
          value: (d['employee_number'] ?? 'N/A').toString(),
          icon: Icons.badge_outlined,
        ),
        HospitalDetailField(
          label: 'Specialist',
          value: (d['specialist'] ?? '').toString(),
          icon: Icons.star_outline_rounded,
        ),
        HospitalDetailField(
          label: 'Qualification',
          value: (d['qualification'] ?? '').toString(),
          icon: Icons.school_outlined,
        ),
        HospitalDetailField(
          label: 'Mobile Number',
          value: (d['phone'] ?? '').toString(),
          icon: Icons.phone_rounded,
        ),
        HospitalDetailField(
          label: 'Email Address',
          value: (d['email'] ?? '').toString(),
          icon: Icons.email_outlined,
        ),
      ],
      actions: [
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            Get.toNamed(AppConstants.doctorListManagement);
          },
          icon: const Icon(Icons.list_alt_rounded, size: 18),
          label: const Text('Manage Doctors'),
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
          title: const Text('Doctors'),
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
              tooltip: 'Full Doctor Directory',
              isAccent: true,
              onPressed: () {
                HapticUtils.light();
                Get.toNamed(AppConstants.doctorListManagement);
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
                'Doctor Management',
                'Onboard specialists, manage departments, and track schedules',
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
                        AddDoctorHelper.addDoctorSheet(context);
                      },
                      icon: const Icon(Icons.person_add_rounded, size: 18),
                      label: const Text('Add Doctor'),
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
                        Get.toNamed(AppConstants.doctorListManagement);
                      },
                      icon: const Icon(Icons.list_rounded, size: 18),
                      label: const Text('View All'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Obx(() {
                final list = _doctorController.adminDoctorList;
                final activeCount = list
                    .where((doctor) => doctor['status'] == 1)
                    .length;
                final inactiveCount = list.length - activeCount;
                final deptCount = _doctorController.departments.length;
                final preview = list.take(5).toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DashboardCard.buildCountGrid([
                      DashboardCard(
                        title: 'Total Doctors',
                        icon: Icons.medical_services_rounded,
                        count: '${list.length}',
                        onTap: () => Get.toNamed(
                          AppConstants.doctorListManagement,
                          arguments: const {'title': 'Doctor List'},
                        ),
                      ),
                      DashboardCard(
                        title: 'Active Doctors',
                        icon: Icons.verified_user_rounded,
                        count: '$activeCount',
                        accentColor: AppTheme.successColor,
                        onTap: () => Get.toNamed(
                          AppConstants.doctorListManagement,
                          arguments: const {
                            'statusFilter': 1,
                            'title': 'Active Doctors',
                          },
                        ),
                      ),
                      DashboardCard(
                        title: 'Inactive',
                        icon: Icons.person_off_rounded,
                        count: '$inactiveCount',
                        accentColor: AppTheme.warningColor,
                        onTap: () => Get.toNamed(
                          AppConstants.doctorListManagement,
                          arguments: const {
                            'statusFilter': 0,
                            'title': 'Inactive Doctors',
                          },
                        ),
                      ),
                      DashboardCard(
                        title: 'Departments',
                        icon: Icons.local_hospital_rounded,
                        count: '$deptCount',
                        accentColor: AppTheme.tealAccent,
                        onTap: () => Get.toNamed(
                          AppConstants.doctorListManagement,
                          arguments: const {
                            'showDepartments': true,
                            'title': 'Doctors by Department',
                          },
                        ),
                      ),
                    ]),
                    const SizedBox(height: 18),
                    HospitalSectionHeader(
                      title: 'Doctors Directory',
                      subtitle: 'Tap any doctor for credentials & contact',
                      actionLabel: 'View All',
                      onAction: () =>
                          Get.toNamed(AppConstants.doctorListManagement),
                    ),
                    const SizedBox(height: 10),
                    if (_doctorController.isLoading.value && list.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (preview.isEmpty)
                      const HospitalEmptyState(
                        icon: Icons.medical_services_outlined,
                        title: 'No doctors added yet',
                      )
                    else
                      ...preview.map((raw) {
                        final d = Map<String, dynamic>.from(raw as Map);
                        final name = formatDoctorName(
                          d['name'] ??
                              '${d['first_name'] ?? ''} ${d['surname'] ?? ''}',
                        );
                        final dept = (d['department_name'] ?? 'General')
                            .toString();
                        final spec = (d['specialist'] ?? '').toString();
                        final isActive = d['status'] == 1;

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
                                _openDoctorDetail(d);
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
                                  Icons.medical_services_rounded,
                                  color: scheme.primary,
                                  size: 21,
                                ),
                              ),
                              title: Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  spec.isNotEmpty ? '$dept • $spec' : dept,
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
