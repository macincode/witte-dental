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
import 'package:witte_dental_pms/features/shared/widgets/app_avatar.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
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
      imageUrl: d['image']?.toString(),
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
        HospitalDetailField(
          label: 'Gender',
          value: (d['gender'] ?? '').toString(),
          icon: Icons.wc_rounded,
        ),
        HospitalDetailField(
          label: 'Experience',
          value: (d['experience'] ?? '').toString().trim().isNotEmpty
              ? '${d['experience']} yrs'
              : '',
          icon: Icons.work_history_outlined,
        ),
        HospitalDetailField(
          label: 'Address',
          value: (d['address'] ?? '').toString(),
          icon: Icons.location_on_outlined,
        ),
      ],
      // actions: [
      //   FilledButton.icon(
      //     onPressed: () {
      //       Navigator.of(context).pop();
      //       Get.toNamed(AppConstants.doctorListManagement);
      //     },
      //     icon: const Icon(Icons.list_alt_rounded, size: 18),
      //     label: const Text('Manage Doctors'),
      //   ),
      // ],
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
                'Doctors',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Specialists, Departments & Credentials',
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
          //       _load();
          //     },
          //   ),
          //   const SizedBox(width: 12),
          // ],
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
                      ...preview.asMap().entries.map((entry) {
                        final d = Map<String, dynamic>.from(entry.value as Map);
                        return _buildDoctorPreviewCard(
                          context,
                          d,
                          index: entry.key,
                          isDark: isDark,
                          pureDark: pureDark,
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

  Widget _buildDoctorPreviewCard(
    BuildContext context,
    Map<String, dynamic> d, {
    required int index,
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = formatDoctorName(
      d['name'] ?? '${d['first_name'] ?? ''} ${d['surname'] ?? ''}',
    );
    final dept = (d['department_name'] ?? 'General Dentistry')
        .toString()
        .trim();
    final spec = (d['specialist'] ?? '').toString().trim();
    final empNo = (d['employee_number'] ?? '').toString().trim();
    final phone = (d['phone'] ?? '').toString().trim();
    final isActive = d['status'] == 1;
    final statusLabel = isActive ? 'Active' : 'Inactive';
    final statusTone = AppTheme.statusColor(statusLabel);

    final accents = [
      scheme.primary,
      AppTheme.tealAccent,
      AppTheme.tertiaryColor,
      AppTheme.secondaryColor,
    ];
    final accent = accents[index % accents.length];

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.light();
            _openDoctorDetail(d);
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
                AppAvatar(
                  imageUrl: d['image'],
                  name: name,
                  size: 44,
                  borderRadius: 12,
                  backgroundColor: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                  foregroundColor: isDark
                      ? Color.lerp(accent, Colors.white, 0.25)
                      : accent,
                  borderColor: accent.withValues(alpha: 0.28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        spec.isNotEmpty ? '$dept • $spec' : dept,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (phone.isNotEmpty || empNo.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            if (phone.isNotEmpty) ...[
                              Icon(
                                Icons.phone_outlined,
                                size: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  phone,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                            if (phone.isNotEmpty && empNo.isNotEmpty)
                              Text(
                                ' • ',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            if (empNo.isNotEmpty)
                              Text(
                                empNo,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: isDark
                                      ? Color.lerp(
                                          scheme.primary,
                                          Colors.white,
                                          0.25,
                                        )
                                      : scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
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
