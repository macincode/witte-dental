import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';

import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_staff_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/app_avatar.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

class StafflistManagement extends StatefulWidget {
  const StafflistManagement({super.key});

  @override
  State<StafflistManagement> createState() => _StafflistManagementState();
}

class _StafflistManagementState extends State<StafflistManagement> {
  final AdminStaffController _staffController = Get.put(AdminStaffController());
  final TextEditingController _searchController = TextEditingController();
  final RxString _searchQuery = ''.obs;
  final RxString _selectedCategory = 'All'.obs;
  int? _statusFilter;
  bool _showCategoryBar = false;
  String _screenTitle = 'Staff List';

  static const List<String> _defaultRoleNames = [
    'Admin',
    'Clinical Assistant',
    'Laboratory',
    'Radiology',
    'Pharmacist',
    'Auditor',
    'Maid',
  ];

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map) {
      if (args['title'] is String && (args['title'] as String).isNotEmpty) {
        _screenTitle = args['title'] as String;
      }
      if (args['statusFilter'] is int) {
        _statusFilter = args['statusFilter'] as int;
      }
      if (args['showCategories'] == true) {
        _showCategoryBar = true;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _staffController
        ..getStaffListData()
        ..loadStaffCategories();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openStaffDetail(BuildContext context, Map<String, dynamic> s) {
    final name = (s['name'] ?? '${s['first_name'] ?? ''} ${s['surname'] ?? ''}')
        .toString()
        .trim();
    final isActive = s['status'] == 1;
    final staffId = int.tryParse(s['id']?.toString() ?? '') ?? 0;
    final errorColor = Theme.of(context).colorScheme.error;

    HospitalDetailSheet.show(
      context,
      title: name.isNotEmpty ? name : 'Staff Member',
      subtitle: (s['staff_category'] ?? 'Staff').toString(),
      badge: isActive ? 'Active' : 'Inactive',
      icon: Icons.badge_rounded,
      imageUrl: s['image']?.toString(),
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
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: errorColor,
            side: BorderSide(color: errorColor.withValues(alpha: 0.4)),
          ),
          onPressed: () {
            HapticUtils.medium();
            Navigator.of(context).pop();
            if (staffId > 0) {
              _staffController.deleteStaffData(staffId);
            }
          },
          icon: const Icon(Icons.delete_outline_rounded, size: 18),
          label: const Text('Delete'),
        ),
        FilledButton.icon(
          onPressed: () {
            HapticUtils.light();
            Navigator.of(context).pop();
            AddStaffHelper.addStaffSheet(context, staffData: s);
          },
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('Edit Staff'),
        ),
      ],
    );
  }

  void _clearAllFilters() {
    _searchController.clear();
    _searchQuery.value = '';
    _selectedCategory.value = 'All';
    setState(() => _statusFilter = null);
  }

  List<String> _resolveCategories() {
    final apiCats = _staffController.staffCategories
        .map(
          (c) =>
              (c['category_name'] ??
                      c['title'] ??
                      c['name'] ??
                      c['staff_category'] ??
                      '')
                  .toString()
                  .trim(),
        )
        .where((c) => c.isNotEmpty);
    final all = <String>{
      ..._defaultRoleNames,
      ...apiCats,
      ..._staffController.adminStaffList
          .map((s) => (s['staff_category'] ?? '').toString().trim())
          .where((c) => c.isNotEmpty),
    }.toList();
    // Show populated roles before empty ones so active branch roles appear first.
    final populated = all.where((r) => _countForRole(r) > 0).toList();
    final empty = all.where((r) => _countForRole(r) == 0).toList();
    return ['All', ...populated, ...empty];
  }

  int _countForRole(String role) {
    final base = _statusFilter == null
        ? _staffController.adminStaffList
        : _staffController.adminStaffList
              .where((s) => (s as Map)['status'] == _statusFilter)
              .toList();
    if (role == 'All') return base.length;
    return base
        .where((s) => ((s as Map)['staff_category'] ?? '').toString() == role)
        .length;
  }

  IconData _iconForRole(String role) {
    switch (role.trim().toLowerCase()) {
      case 'all':
        return Icons.groups_outlined;
      case 'admin':
        return Icons.admin_panel_settings_outlined;
      case 'clinical assistant':
        return Icons.medical_services_outlined;
      case 'laboratory':
        return Icons.biotech_outlined;
      case 'radiology':
        return Icons.qr_code_scanner_rounded;
      case 'pharmacist':
        return Icons.medication_outlined;
      case 'auditor':
        return Icons.fact_check_outlined;
      case 'maid':
        return Icons.cleaning_services_outlined;
      case 'front desk':
        return Icons.support_agent_rounded;
      default:
        return Icons.badge_outlined;
    }
  }

  Future<void> _showCategoryFilterSheet() async {
    HapticUtils.selection();
    final roles = _resolveCategories();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: pureDark
                ? const Border(
                    top: BorderSide(color: AppTheme.pureDarkBorderColor),
                  )
                : null,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 14, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(
                            alpha: isDark ? 0.18 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: scheme.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Icon(
                          Icons.category_rounded,
                          color: scheme.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Filter by Role Category',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Choose an RBAC role to filter staff',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_selectedCategory.value != 'All')
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop('All'),
                          child: const Text('Reset'),
                        ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: 0.8,
                  color: borderColor.withValues(alpha: 0.65),
                ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                    itemCount: roles.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final role = roles[idx];
                      final count = _countForRole(role);
                      final isSelected = _selectedCategory.value == role;
                      final accent = isSelected
                          ? scheme.primary
                          : scheme.onSurfaceVariant;
                      return Material(
                        color: isSelected
                            ? scheme.primary.withValues(
                                alpha: isDark ? 0.16 : 0.08,
                              )
                            : (pureDark
                                  ? AppTheme.pureDarkContainerHigh
                                  : scheme.surface),
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            HapticUtils.selection();
                            Navigator.of(ctx).pop(role);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? scheme.primary
                                    : borderColor,
                                width: isSelected ? 1.4 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(
                                      alpha: isSelected
                                          ? (isDark ? 0.22 : 0.14)
                                          : (isDark ? 0.14 : 0.08),
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    _iconForRole(role),
                                    size: 18,
                                    color: isSelected
                                        ? (isDark
                                              ? Color.lerp(
                                                  scheme.primary,
                                                  Colors.white,
                                                  0.25,
                                                )
                                              : scheme.primary)
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    role,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: isSelected
                                          ? (isDark
                                                ? Color.lerp(
                                                    scheme.primary,
                                                    Colors.white,
                                                    0.25,
                                                  )
                                                : scheme.primary)
                                          : scheme.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? scheme.primary.withValues(alpha: 0.18)
                                        : (pureDark
                                              ? AppTheme.pureDarkBackgroundColor
                                              : scheme.surfaceContainerHighest),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '$count',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  isSelected
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 20,
                                  color: isSelected
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant.withValues(
                                          alpha: 0.55,
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      _selectedCategory.value = picked;
    }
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

    return Scaffold(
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
              _screenTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'RBAC Categories & Branch Roster',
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
        actions: [
          AppBarActionButton(
            tooltip: _showCategoryBar
                ? 'Hide Role Categories'
                : 'Filter by Role Category',
            icon: _showCategoryBar
                ? Icons.category_rounded
                : Icons.category_outlined,
            isAccent: _showCategoryBar,
            onPressed: () {
              HapticUtils.selection();
              setState(() => _showCategoryBar = !_showCategoryBar);
            },
          ),
          const SizedBox(width: 6),
          // Preserved Refresh action for reuse:
          // AppBarActionButton(
          //   icon: Icons.refresh_rounded,
          //   tooltip: 'Refresh',
          //   onPressed: () {
          //     HapticUtils.light();
          //     _staffController.getStaffListData();
          //   },
          // ),
          // const SizedBox(width: 6),
          AppBarActionButton(
            icon: Icons.person_add_rounded,
            tooltip: 'Add Staff',
            isAccent: true,
            onPressed: () {
              HapticUtils.light();
              AddStaffHelper.addStaffSheet(context);
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            color: cardColor,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Obx(() {
                    final hasQuery = _searchQuery.value.isNotEmpty;
                    return TextField(
                      controller: _searchController,
                      onChanged: (val) => _searchQuery.value = val,
                      decoration: InputDecoration(
                        hintText: 'Search by staff name, phone, category...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                        fillColor: pureDark
                            ? AppTheme.pureDarkBackgroundColor
                            : (isDark
                                  ? scheme.surfaceContainerHighest
                                  : AppTheme.lightThemeBackgroundColor
                                        .withValues(alpha: 0.7)),
                        suffixIcon: hasQuery
                            ? IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  _searchQuery.value = '';
                                },
                              )
                            : null,
                      ),
                    );
                  }),
                ),
                const SizedBox(width: 10),
                Obx(() {
                  final hasCat = _selectedCategory.value != 'All';
                  return Material(
                    color: hasCat
                        ? scheme.primary
                        : scheme.primary.withValues(alpha: isDark ? 0.18 : 0.1),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _showCategoryFilterSheet,
                      child: Container(
                        height: 44,
                        width: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: hasCat
                                ? scheme.primary
                                : scheme.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Icon(
                          Icons.tune_rounded,
                          size: 20,
                          color: hasCat ? Colors.white : scheme.primary,
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          Obx(() {
            final showStatusChip = _statusFilter != null;
            final showBar =
                _showCategoryBar || _selectedCategory.value != 'All';
            if (!showStatusChip && !showBar) return const SizedBox.shrink();

            final roles = _resolveCategories();

            return ColoredBox(
              color: cardColor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showStatusChip)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: InputChip(
                        label: Text(
                          _statusFilter == 1
                              ? 'Status: Active'
                              : 'Status: Inactive',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        deleteIcon: const Icon(Icons.close_rounded, size: 15),
                        onDeleted: () => setState(() => _statusFilter = null),
                      ),
                    ),
                  if (showBar)
                    SizedBox(
                      height: 46,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        itemCount: roles.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final role = roles[idx];
                          final count = _countForRole(role);
                          final selected = _selectedCategory.value == role;
                          final chipInk = selected
                              ? (isDark
                                    ? Color.lerp(
                                        scheme.primary,
                                        Colors.white,
                                        0.25,
                                      )!
                                    : scheme.primary)
                              : scheme.onSurface;
                          return ChoiceChip(
                            avatar: Icon(
                              _iconForRole(role),
                              size: 15,
                              color: selected
                                  ? chipInk
                                  : scheme.onSurfaceVariant,
                            ),
                            label: Text(
                              '$role ($count)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: chipInk,
                              ),
                            ),
                            selected: selected,
                            showCheckmark: false,
                            backgroundColor: pureDark
                                ? AppTheme.pureDarkContainerHigh
                                : cardColor,
                            selectedColor: scheme.primary.withValues(
                              alpha: isDark ? 0.22 : 0.12,
                            ),
                            side: BorderSide(
                              color: selected ? scheme.primary : borderColor,
                              width: selected ? 1.3 : 1,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            onSelected: (_) {
                              HapticUtils.selection();
                              _selectedCategory.value = role;
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          }),
          Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.45),
          ),
          Expanded(
            child: Obx(() {
              if (_staffController.isLoading.value &&
                  _staffController.adminStaffList.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              final query = _searchQuery.value.toLowerCase();
              final categoryFilter = _selectedCategory.value;
              final filtered = _staffController.adminStaffList.where((staff) {
                final map = staff as Map;
                final matchesStatus =
                    _statusFilter == null || map['status'] == _statusFilter;
                final name =
                    (map['name'] ??
                            '${map['first_name'] ?? ''} ${map['surname'] ?? ''}')
                        .toString()
                        .toLowerCase();
                final phone = (map['phone'] ?? '').toString().toLowerCase();
                final cat = (map['staff_category'] ?? '').toString();
                final empNo = (map['employee_number'] ?? '')
                    .toString()
                    .toLowerCase();
                final matchesQuery =
                    query.isEmpty ||
                    name.contains(query) ||
                    phone.contains(query) ||
                    empNo.contains(query) ||
                    cat.toLowerCase().contains(query);
                final matchesCat =
                    categoryFilter == 'All' || cat == categoryFilter;
                return matchesStatus && matchesQuery && matchesCat;
              }).toList();

              final hasActiveFilters =
                  query.isNotEmpty ||
                  categoryFilter != 'All' ||
                  _statusFilter != null;

              if (filtered.isEmpty) {
                return RefreshIndicator(
                  onRefresh: _staffController.getStaffListData,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 60),
                      HospitalEmptyState(
                        icon: Icons.badge_outlined,
                        title: 'No staff members found',
                        subtitle: hasActiveFilters
                            ? 'Try clearing your search, role category, or status filter.'
                            : 'Add staff members to manage branch roles and access.',
                        action: hasActiveFilters
                            ? OutlinedButton.icon(
                                onPressed: _clearAllFilters,
                                icon: const Icon(
                                  Icons.filter_alt_off_rounded,
                                  size: 18,
                                ),
                                label: const Text('Clear Filters'),
                              )
                            : null,
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: _staffController.getStaffListData,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final staff = Map<String, dynamic>.from(
                      filtered[index] as Map,
                    );
                    return _buildStaffCard(
                      context,
                      staff,
                      index: index,
                      isDark: isDark,
                      pureDark: pureDark,
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildStaffCard(
    BuildContext context,
    Map<String, dynamic> staff, {
    required int index,
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final staffName =
        (staff['name'] ??
                '${staff['first_name'] ?? ''} ${staff['surname'] ?? ''}')
            .toString()
            .trim();
    final category = (staff['staff_category'] ?? 'Staff').toString().trim();
    final phone = (staff['phone'] ?? '').toString().trim();
    final email = (staff['email'] ?? '').toString().trim();
    final empNo = (staff['employee_number'] ?? 'N/A').toString().trim();
    final isActive = staff['status'] == 1;
    final statusLabel = isActive ? 'Active' : 'Inactive';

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
            _openStaffDetail(context, staff);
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppAvatar(
                      imageUrl: staff['image']?.toString(),
                      name: staffName.isNotEmpty ? staffName : 'S',
                      size: 42,
                      backgroundColor: accent.withValues(
                        alpha: isDark ? 0.18 : 0.12,
                      ),
                      foregroundColor: isDark
                          ? Color.lerp(accent, Colors.white, 0.25)
                          : accent,
                      borderColor: accent.withValues(alpha: 0.28),
                      fontSize: 16,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            staffName.isNotEmpty ? staffName : 'Staff Member',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.badge_outlined,
                                size: 12.5,
                                color: AppTheme.tealAccent,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '$category • $empNo',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11.5,
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    HospitalStatusBadge(label: statusLabel),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
                if (phone.isNotEmpty || email.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: pureDark
                          ? AppTheme.pureDarkBackgroundColor
                          : scheme.surfaceContainerHighest.withValues(
                              alpha: isDark ? 0.5 : 0.45,
                            ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (phone.isNotEmpty)
                          Row(
                            children: [
                              Icon(
                                Icons.phone_outlined,
                                size: 13,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  phone,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (phone.isNotEmpty && email.isNotEmpty)
                          const SizedBox(height: 4),
                        if (email.isNotEmpty)
                          Row(
                            children: [
                              Icon(
                                Icons.email_outlined,
                                size: 13,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AddStaffHelper {
  static Future<void> addStaffSheet(
    BuildContext context, {
    Map<String, dynamic>? staffData,
  }) {
    final staffController = Get.put(AdminStaffController());
    if (staffController.staffCategories.isEmpty) {
      staffController.loadStaffCategories();
    }

    final firstNameController = TextEditingController(
      text: (staffData?['first_name'] ?? staffData?['name'] ?? '').toString(),
    );
    final surnameController = TextEditingController(
      text: (staffData?['surname'] ?? '').toString(),
    );
    final phoneController = TextEditingController(
      text: (staffData?['phone'] ?? '').toString(),
    );
    final emailController = TextEditingController(
      text: (staffData?['email'] ?? '').toString(),
    );
    final aadharController = TextEditingController(
      text: (staffData?['aadhar_number'] ?? '').toString(),
    );
    final ageController = TextEditingController(
      text: staffData?['age']?.toString() ?? '',
    );
    final dobController = TextEditingController(
      text: (staffData?['dob'] ?? '').toString(),
    );
    final qualificationController = TextEditingController(
      text: (staffData?['qualification'] ?? '').toString(),
    );
    final addressController = TextEditingController(
      text: (staffData?['address'] ?? '').toString(),
    );
    final passwordController = TextEditingController();
    final confirmPasswordController = TextEditingController();

    var selectedCategoryId =
        int.tryParse(staffData?['staff_category_id']?.toString() ?? '') ?? 2;
    var selectedGender = (staffData?['gender'] ?? 'Male').toString();
    var submitting = false;
    var showPassword = false;
    var showConfirmPassword = false;
    final isEdit = staffData != null;
    Uint8List? pickedPhotoBytes;
    String? pickedPhotoBase64;
    var photoRemoved = false;
    final existingImage = (staffData?['image'] ?? '').toString();

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final fieldStyle = Theme.of(ctx).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w500);

          Future<void> submitForm() async {
            final phoneErr = AppConstants.validateFixedDigits(
              phoneController.text,
              length: 10,
              label: 'Mobile number',
            );
            if (phoneErr != null) {
              Get.snackbar(
                'Validation Error',
                phoneErr,
                snackPosition: SnackPosition.BOTTOM,
              );
              return;
            }
            final aadharErr = AppConstants.validateFixedDigits(
              aadharController.text,
              length: 12,
              label: 'Aadhaar number',
            );
            if (aadharErr != null) {
              Get.snackbar(
                'Validation Error',
                aadharErr,
                snackPosition: SnackPosition.BOTTOM,
              );
              return;
            }
            if (!isEdit) {
              final pwErr = AppConstants.validateStrongPassword(
                passwordController.text,
              );
              if (pwErr != null) {
                Get.snackbar(
                  'Password Error',
                  pwErr,
                  snackPosition: SnackPosition.BOTTOM,
                );
                return;
              }
            }

            setModalState(() => submitting = true);
            final fullName =
                '${firstNameController.text.trim()} ${surnameController.text.trim()}'
                    .trim();
            final payload = <String, dynamic>{
              if (isEdit) 'id': staffData['id'],
              'name': fullName,
              'first_name': firstNameController.text.trim(),
              'surname': surnameController.text.trim(),
              'staff_category_id': selectedCategoryId,
              'phone': phoneController.text.trim(),
              'email': emailController.text.trim(),
              'aadhar_number': aadharController.text.trim(),
              'age': int.tryParse(ageController.text.trim()) ?? 0,
              if (dobController.text.trim().isNotEmpty)
                'dob': dobController.text.trim(),
              'gender': selectedGender,
              'qualification': qualificationController.text.trim(),
              'address': addressController.text.trim(),
              if (pickedPhotoBase64 != null)
                'image': pickedPhotoBase64
              else if (isEdit && photoRemoved)
                'image': ''
              else if (isEdit && existingImage.isNotEmpty)
                'image': existingImage,
              if (!isEdit) ...{
                'password': passwordController.text,
                'confirm_password': confirmPasswordController.text,
              },
            };

            final ok = isEdit
                ? await staffController.updateStaffData(payload)
                : await staffController.addStaffData(payload);
            if (ok && ctx.mounted) {
              Navigator.pop(ctx);
            } else if (ctx.mounted) {
              setModalState(() => submitting = false);
            }
          }

          return HospitalFormSheetScaffold(
            title: isEdit ? 'Update Staff' : 'Add Staff Member',
            subtitle: 'RBAC category, credentials & branch access',
            icon: Icons.badge_rounded,
            submitLabel: isEdit ? 'Update Staff' : 'Add Staff',
            isSubmitting: submitting,
            onSubmit: submitForm,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: ProfilePhotoPicker(
                    displayName:
                        '${firstNameController.text} ${surnameController.text}'
                            .trim()
                            .isNotEmpty
                        ? '${firstNameController.text} ${surnameController.text}'
                              .trim()
                        : 'Staff Member',
                    existingImageUrl: existingImage,
                    pickedBytes: pickedPhotoBytes,
                    removed: photoRemoved,
                    onImagePicked: (bytes, base64Uri) {
                      setModalState(() {
                        pickedPhotoBytes = bytes;
                        pickedPhotoBase64 = base64Uri;
                        photoRemoved = false;
                      });
                    },
                    onImageRemoved: () {
                      setModalState(() {
                        pickedPhotoBytes = null;
                        pickedPhotoBase64 = null;
                        photoRemoved = true;
                      });
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const HospitalFormSectionHeader(
                  title: 'Personal Details',
                  icon: Icons.person_outline_rounded,
                  topPadding: 0,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: firstNameController,
                        style: fieldStyle,
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'First Name *',
                          hintText: 'Arjun',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: surnameController,
                        style: fieldStyle,
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'Surname',
                          hintText: 'Nair',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneController,
                  style: fieldStyle,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  maxLength: 10,
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Phone (10 digits) *',
                    hintText: 'Enter 10-digit mobile number',
                    prefixIcon: Icons.phone_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailController,
                  style: fieldStyle,
                  keyboardType: TextInputType.emailAddress,
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Email *',
                    hintText: 'staff@clinic.com',
                    prefixIcon: Icons.email_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: ageController,
                        style: fieldStyle,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(3),
                        ],
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'Age *',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: dobController,
                        style: fieldStyle,
                        readOnly: true,
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'DOB (YYYY-MM-DD)',
                          prefixIcon: Icons.calendar_today_outlined,
                        ),
                        onTap: () async {
                          final initial =
                              DateTime.tryParse(dobController.text.trim()) ??
                              DateTime(1995);
                          final now = DateTime.now();
                          final pickedDate = await showDatePicker(
                            context: ctx,
                            initialDate: initial.isAfter(now) ? now : initial,
                            firstDate: DateTime(1900),
                            lastDate: now,
                          );
                          if (pickedDate != null) {
                            final computedAge =
                                AppConstants.calculateAgeFromDob(pickedDate);
                            setModalState(() {
                              dobController.text =
                                  '${pickedDate.year}-${pickedDate.month.toString().padLeft(2, '0')}-${pickedDate.day.toString().padLeft(2, '0')}';
                              ageController.text = '$computedAge';
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  style: fieldStyle,
                  initialValue:
                      ['Male', 'Female', 'Other'].contains(selectedGender)
                      ? selectedGender
                      : 'Male',
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Gender',
                    prefixIcon: Icons.wc_rounded,
                  ),
                  items: const ['Male', 'Female', 'Other']
                      .map(
                        (g) =>
                            DropdownMenuItem<String>(value: g, child: Text(g)),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() => selectedGender = val);
                    }
                  },
                ),
                const HospitalFormSectionHeader(
                  title: 'Role & Credentials',
                  icon: Icons.badge_outlined,
                  topPadding: 18,
                ),
                Obx(() {
                  final categories = staffController.staffCategories;
                  const fallback = <Map<String, dynamic>>[
                    {'id': 1, 'name': 'Admin'},
                    {'id': 2, 'name': 'Clinical Assistant'},
                    {'id': 3, 'name': 'Laboratory'},
                    {'id': 4, 'name': 'Radiology'},
                    {'id': 5, 'name': 'Pharmacist'},
                    {'id': 6, 'name': 'Auditor'},
                    {'id': 7, 'name': 'Maid'},
                  ];
                  final items = categories.isNotEmpty
                      ? categories
                            .whereType<Map>()
                            .map(Map<String, dynamic>.from)
                            .toList()
                      : fallback;
                  final validCategoryValue =
                      items.any(
                        (c) =>
                            int.tryParse(c['id'].toString()) ==
                            selectedCategoryId,
                      )
                      ? selectedCategoryId
                      : int.tryParse(items.first['id'].toString());
                  if (validCategoryValue != null &&
                      validCategoryValue != selectedCategoryId) {
                    selectedCategoryId = validCategoryValue;
                  }
                  return DropdownButtonFormField<int>(
                    style: fieldStyle,
                    isExpanded: true,
                    initialValue: validCategoryValue,
                    decoration: hospitalFormDecoration(
                      ctx,
                      labelText: 'Staff Category *',
                      prefixIcon: Icons.category_outlined,
                    ),
                    items: items
                        .map(
                          (c) => DropdownMenuItem<int>(
                            value: int.tryParse(c['id'].toString()) ?? 2,
                            child: Text(
                              (c['name'] ?? c['category_name'] ?? '')
                                  .toString(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() => selectedCategoryId = val);
                      }
                    },
                  );
                }),
                const SizedBox(height: 12),
                TextField(
                  controller: aadharController,
                  style: fieldStyle,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(12),
                  ],
                  maxLength: 12,
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Aadhaar Number (12 digits) *',
                    hintText: 'Enter 12-digit Aadhaar number',
                    prefixIcon: Icons.credit_card_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: qualificationController,
                  style: fieldStyle,
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Qualification',
                    hintText: 'Degree or diploma',
                    prefixIcon: Icons.school_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: addressController,
                  style: fieldStyle,
                  maxLines: 2,
                  minLines: 1,
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Address',
                    hintText: 'Residential or branch address',
                    prefixIcon: Icons.location_on_outlined,
                  ),
                ),
                if (!isEdit) ...[
                  const HospitalFormSectionHeader(
                    title: 'Account Security',
                    icon: Icons.lock_outline_rounded,
                    topPadding: 18,
                  ),
                  TextField(
                    controller: passwordController,
                    obscureText: !showPassword,
                    style: fieldStyle,
                    decoration: hospitalFormDecoration(
                      ctx,
                      labelText: 'Password *',
                      helperText: '6-16 chars, 1 uppercase, 1 number, 1 symbol',
                      prefixIcon: Icons.lock_outline_rounded,
                      suffixIcon: IconButton(
                        tooltip: showPassword
                            ? 'Hide password'
                            : 'Show password',
                        icon: Icon(
                          showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 18,
                        ),
                        onPressed: () =>
                            setModalState(() => showPassword = !showPassword),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmPasswordController,
                    obscureText: !showConfirmPassword,
                    style: fieldStyle,
                    decoration: hospitalFormDecoration(
                      ctx,
                      labelText: 'Confirm Password *',
                      prefixIcon: Icons.verified_user_outlined,
                      suffixIcon: IconButton(
                        tooltip: showConfirmPassword
                            ? 'Hide password'
                            : 'Show password',
                        icon: Icon(
                          showConfirmPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 18,
                        ),
                        onPressed: () => setModalState(
                          () => showConfirmPassword = !showConfirmPassword,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
