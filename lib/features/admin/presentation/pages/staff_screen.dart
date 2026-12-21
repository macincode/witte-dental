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
      // actions: [
      //   FilledButton.icon(
      //     onPressed: () {
      //       Navigator.of(context).pop();
      //       Get.toNamed(AppConstants.staffListManagement);
      //     },
      //     icon: const Icon(Icons.list_alt_rounded, size: 18),
      //     label: const Text('Open Staff Roster'),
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
                'Staff',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'RBAC Roles & Branch Roster',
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
                      ...preview.asMap().entries.map((entry) {
                        final s = Map<String, dynamic>.from(entry.value as Map);
                        return _buildStaffPreviewCard(
                          context,
                          s,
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

  Widget _buildStaffPreviewCard(
    BuildContext context,
    Map<String, dynamic> s, {
    required int index,
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = (s['name'] ?? '${s['first_name'] ?? ''} ${s['surname'] ?? ''}')
        .toString()
        .trim();
    final cat = (s['staff_category'] ?? 'Staff').toString().trim();
    final phone = (s['phone'] ?? '').toString().trim();
    final empNo = (s['employee_number'] ?? '').toString().trim();
    final isActive = s['status'] == 1;
    final statusLabel = isActive ? 'Active' : 'Inactive';
    final statusTone = AppTheme.statusColor(statusLabel);

    final accents = [
      scheme.primary,
      AppTheme.tealAccent,
      AppTheme.tertiaryColor,
      AppTheme.secondaryColor,
    ];
    final accent = accents[index % accents.length];
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'S';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.light();
            _openStaffDetail(s);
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
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: accent.withValues(alpha: 0.28)),
                  ),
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
                      Text(
                        name.isNotEmpty ? name : 'Staff Member',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        phone.isNotEmpty ? '$cat • $phone' : cat,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (empNo.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          empNo,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isDark
                                ? Color.lerp(scheme.primary, Colors.white, 0.25)
                                : scheme.primary,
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
