import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_patient_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_patient_detail_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/patient_list_management.dart';
import 'package:witte_dental_pms/features/shared/widgets/admin_bottom_nav.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

import '../../../shared/widgets/network_aware_widget.dart';

class PatientScreen extends StatefulWidget {
  const PatientScreen({super.key, this.embedded = false, this.onOpenDrawer});

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<PatientScreen> createState() => _PatientScreenState();
}

class _PatientScreenState extends State<PatientScreen> {
  late final AdminPatientController _patientController =
      Get.isRegistered<AdminPatientController>()
      ? Get.find<AdminPatientController>()
      : Get.put(AdminPatientController());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _patientController.getPatientListData();
    });
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  void _openPatientDetail(Map<String, dynamic> p) {
    HapticUtils.light();
    Get.to(() => AdminPatientDetailScreen(patient: p));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);

    return NetworkAwareWidget(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        drawer: widget.embedded ? null : const RoleBasedDrawer(),
        bottomNavigationBar: widget.embedded
            ? null
            : AdminBottomNavBar.forCurrentUser(),
        appBar: AppBar(
          backgroundColor: pureDark
              ? AppTheme.pureDarkSurfaceColor
              : scheme.surface,
          surfaceTintColor: Colors.transparent,
          leadingWidth: AppLogoDrawerButton.barLeadingWidth,
          titleSpacing: AppLogoDrawerButton.barTitleSpacing,
          leading: widget.embedded
              ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
              : AppLogoDrawerButton.auto(context),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Patients',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Directory & Registration',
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
              color:
                  (pureDark
                          ? AppTheme.pureDarkBorderColor
                          : scheme.outlineVariant)
                      .withValues(alpha: 0.65),
            ),
          ),
          actions: [
            AppBarActionButton(
              icon: Icons.list_alt_rounded,
              tooltip: 'Full Patient Directory',
              isAccent: true,
              onPressed: () {
                HapticUtils.light();
                Get.toNamed(AppConstants.patientListManagement);
              },
            ),
            if (widget.embedded ||
                !AppLogoDrawerButton.shouldShowBackButton(context)) ...[
              const SizedBox(width: 8),
              const AppBarNotificationButton(),
            ],
            // Preserved Refresh action for reuse:
            // AppBarActionButton(
            //   icon: Icons.refresh_rounded,
            //   tooltip: 'Refresh',
            //   onPressed: () {
            //     HapticUtils.light();
            //     _patientController.getPatientListData();
            //   },
            // ),
            const SizedBox(width: 12),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _patientController.getPatientListData,
          color: scheme.primary,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              DashboardCard.buildHeaderCard(
                context,
                'Patient Management',
                'Register, search UHID records, and review clinical summaries',
                actionButton: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF0F172A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        HapticUtils.light();
                        AddPatientHelper.addPatientSheet(context);
                      },
                      icon: const Icon(Icons.person_add_rounded, size: 18),
                      label: const Text(
                        'Add Patient',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    // OutlinedButton.icon(
                    //   style: OutlinedButton.styleFrom(
                    //     foregroundColor: Colors.white,
                    //     side: BorderSide(
                    //       color: Colors.white.withValues(alpha: 0.45),
                    //     ),
                    //     shape: RoundedRectangleBorder(
                    //       borderRadius: BorderRadius.circular(12),
                    //     ),
                    //   ),
                    //   onPressed: () {
                    //     HapticUtils.light();
                    //     Get.toNamed(AppConstants.patientListManagement);
                    //   },
                    //   icon: const Icon(Icons.list_rounded, size: 18),
                    //   label: const Text(
                    //     'View All',
                    //     style: TextStyle(fontWeight: FontWeight.w700),
                    //   ),
                    // ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Obx(() {
                final list = _patientController.adminPatientList;
                final maleCount = list
                    .where(
                      (p) => p['gender']?.toString().toLowerCase() == 'male',
                    )
                    .length;
                final femaleCount = list
                    .where(
                      (p) => p['gender']?.toString().toLowerCase() == 'female',
                    )
                    .length;
                final thirtyDaysAgo = DateTime.now().subtract(
                  const Duration(days: 30),
                );
                final newCount = list.where((p) {
                  if (p['created_at'] == null) return false;
                  try {
                    return DateTime.parse(p['created_at'].toString())
                        .isAfter(thirtyDaysAgo);
                  } catch (_) {
                    return false;
                  }
                }).length;
                final preview = list.take(5).toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DashboardCard.buildCountGrid([
                      DashboardCard(
                        title: 'Total Patients',
                        icon: Icons.groups_rounded,
                        count: '${list.length}',
                        onTap: () =>
                            Get.toNamed(AppConstants.patientListManagement),
                      ),
                      DashboardCard(
                        title: 'Male Patients',
                        icon: Icons.male_rounded,
                        count: '$maleCount',
                        accentColor: AppTheme.secondaryColor,
                        onTap: () => Get.toNamed(
                          AppConstants.patientListManagement,
                          arguments: {
                            'genderFilter': 'male',
                            'title': 'Male Patients',
                          },
                        ),
                      ),
                      DashboardCard(
                        title: 'Female Patients',
                        icon: Icons.female_rounded,
                        count: '$femaleCount',
                        accentColor: AppTheme.tertiaryColor,
                        onTap: () => Get.toNamed(
                          AppConstants.patientListManagement,
                          arguments: {
                            'genderFilter': 'female',
                            'title': 'Female Patients',
                          },
                        ),
                      ),
                      DashboardCard(
                        title: 'New (30 days)',
                        icon: Icons.person_add_alt_1_rounded,
                        count: '$newCount',
                        accentColor: AppTheme.successColor,
                        onTap: () =>
                            Get.toNamed(AppConstants.patientListManagement),
                      ),
                    ]),
                    const SizedBox(height: 20),
                    HospitalSectionHeader(
                      title: 'Recent Patients',
                      subtitle: 'Tap a patient to inspect demographics & UHID',
                      actionLabel: 'View All',
                      onAction: () =>
                          Get.toNamed(AppConstants.patientListManagement),
                    ),
                    const SizedBox(height: 10),
                    if (_patientController.isLoading.value && list.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (preview.isEmpty)
                      const HospitalEmptyState(
                        icon: Icons.people_outline_rounded,
                        title: 'No patients registered yet',
                        subtitle: 'Add a new patient to start managing dental records.',
                      )
                    else
                      ...preview.map(
                        (raw) => _buildRecentPatientCard(
                          context,
                          Map<String, dynamic>.from(raw as Map),
                          isDark: isDark,
                          pureDark: pureDark,
                        ),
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

  Widget _buildRecentPatientCard(
    BuildContext context,
    Map<String, dynamic> p, {
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = (p['name'] ?? '${p['first_name'] ?? ''} ${p['surname'] ?? ''}')
        .toString()
        .trim();
    final uhid = (p['global_patient_id'] ?? p['patient_reg_no'] ?? '')
        .toString()
        .trim();
    final phone = (p['phone'] ?? '').toString().trim();
    final age = (p['age'] ?? '').toString().trim();
    final gender = (p['gender'] ?? '').toString().trim();
    final statusRaw = p['status'];
    final statusLabel = statusRaw == null
        ? null
        : (statusRaw == 1 || statusRaw == '1' || statusRaw == true
              ? 'Active'
              : 'Inactive');
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'P';
    final accent = gender.toLowerCase() == 'female'
        ? AppTheme.tertiaryColor
        : AppTheme.tealAccent;
    final demoMeta = [
      if (age.isNotEmpty) 'Age $age',
      if (gender.isNotEmpty) gender,
    ].join(' • ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openPatientDetail(p),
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
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: accent.withValues(alpha: 0.25)),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: isDark
                          ? Color.lerp(accent, Colors.white, 0.25)
                          : accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name.isNotEmpty ? name : 'Patient',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (statusLabel != null) ...[
                            const SizedBox(width: 6),
                            HospitalStatusBadge(label: statusLabel),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.phone_outlined,
                            size: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              phone.isNotEmpty ? phone : 'No phone',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (demoMeta.isNotEmpty) ...[
                            Text(
                              ' • $demoMeta',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (uhid.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(
                              alpha: isDark ? 0.14 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.badge_outlined,
                                size: 12,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  uhid,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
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
