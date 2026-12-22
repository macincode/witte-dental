import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_patient_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_patient_detail_screen.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/app_avatar.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

class PatientlistManagement extends StatefulWidget {
  const PatientlistManagement({super.key});

  @override
  State<PatientlistManagement> createState() => _PatientlistManagementState();
}

class _PatientlistManagementState extends State<PatientlistManagement> {
  late final AdminPatientController _patientController =
      Get.isRegistered<AdminPatientController>()
      ? Get.find<AdminPatientController>()
      : Get.put(AdminPatientController());
  final TextEditingController _searchController = TextEditingController();
  final RxList<dynamic> _filteredPatients = <dynamic>[].obs;
  final RxString _searchQuery = ''.obs;
  String? _selectedFilter;
  String? _selectedFilterValue;
  String? _customTitle;
  late final Worker _patientListWorker;
  Worker? _hospitalSwitchWorker;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map) {
      if (args['genderFilter'] != null) {
        final rawGender = args['genderFilter'].toString().trim();
        if (rawGender.isNotEmpty) {
          _selectedFilter = 'gender';
          _selectedFilterValue = rawGender;
        }
      }
      final title = args['title']?.toString().trim();
      if (title != null && title.isNotEmpty) {
        _customTitle = title;
      }
    }
    _filterPatients(_searchController.text);
    _patientListWorker = ever(_patientController.adminPatientList, (_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _filterPatients(_searchController.text);
      });
    });
    if (Get.isRegistered<AuthController>()) {
      _hospitalSwitchWorker = ever(
        Get.find<AuthController>().hospitalSwitchVersion,
        (_) {
          if (!mounted) return;
          _patientController.getPatientListData().then((_) {
            if (mounted) _filterPatients(_searchController.text);
          });
        },
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _patientController.getPatientListData().then((_) {
        if (mounted) _filterPatients(_searchController.text);
      });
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

  void _openPatientDetail(BuildContext context, Map<String, dynamic> patient) {
    HapticUtils.light();
    Get.to(() => AdminPatientDetailScreen(patient: patient));
  }

  void _filterPatients(String query) {
    _searchQuery.value = query;
    var patients = _patientController.adminPatientList.toList();

    if (_selectedFilter != null && _selectedFilterValue != null) {
      final expected = _selectedFilterValue!.trim().toLowerCase();
      patients = patients.where((patient) {
        final actual = '${(patient as Map)[_selectedFilter] ?? ''}'
            .trim()
            .toLowerCase();
        return actual == expected;
      }).toList();
    }

    if (query.isEmpty) {
      _filteredPatients.value = patients;
    } else {
      _filteredPatients.value = patients.where((patient) {
        final pat = patient as Map;
        final name =
            (pat['name'] ??
                    '${pat['first_name'] ?? ''} ${pat['surname'] ?? ''}')
                .toString()
                .trim()
                .toLowerCase();
        final phone = (pat['phone'] ?? '').toString().toLowerCase();
        final regNo = (pat['patient_reg_no'] ?? '').toString().toLowerCase();
        final globalId = (pat['global_patient_id'] ?? '')
            .toString()
            .toLowerCase();
        final searchLower = query.toLowerCase();
        return name.contains(searchLower) ||
            phone.contains(searchLower) ||
            regNo.contains(searchLower) ||
            globalId.contains(searchLower);
      }).toList();
    }
  }

  void _clearAllFilters() {
    HapticUtils.light();
    _searchController.clear();
    setState(() {
      _selectedFilter = null;
      _selectedFilterValue = null;
    });
    _filterPatients('');
  }

  Future<void> _showFilterOptions(String filterType) async {
    final values =
        _patientController.adminPatientList
            .map((p) => (p as Map)[filterType]?.toString().trim() ?? '')
            .where((v) => v.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPureDark(context);
    final title = filterType == 'gender'
        ? 'Filter by Gender'
        : 'Filter by Patient Type';

    final selectedValue = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : scheme.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Divider(
              height: 1,
              color: pureDark
                  ? AppTheme.pureDarkBorderColor
                  : scheme.outlineVariant,
            ),
            if (values.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No options available yet.',
                  textAlign: TextAlign.center,
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  itemCount: values.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final value = values[idx];
                    final isSelected =
                        _selectedFilter == filterType &&
                        _selectedFilterValue?.toLowerCase() ==
                            value.toLowerCase();
                    return Material(
                      color: isSelected
                          ? scheme.primary.withValues(alpha: 0.12)
                          : (pureDark
                                ? AppTheme.pureDarkContainerHigh
                                : scheme.surfaceContainerHighest.withValues(
                                    alpha: 0.4,
                                  )),
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () => Navigator.of(ctx).pop(value),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: isSelected
                                ? scheme.primary
                                : (pureDark
                                      ? AppTheme.pureDarkBorderColor
                                      : scheme.outlineVariant),
                          ),
                        ),
                        leading: Icon(
                          isSelected
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: isSelected
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                        title: Text(
                          value,
                          style: TextStyle(
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? scheme.primary
                                : scheme.onSurface,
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
    );
    if (selectedValue != null && mounted) {
      setState(() {
        _selectedFilter = filterType;
        _selectedFilterValue = selectedValue;
      });
      _filterPatients(_searchController.text);
    }
  }

  @override
  void dispose() {
    _hospitalSwitchWorker?.dispose();
    _patientListWorker.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    HapticUtils.light();
    await _patientController.getPatientListData();
    if (mounted) _filterPatients(_searchController.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: pureDark
            ? AppTheme.pureDarkSurfaceColor
            : scheme.surface,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _customTitle ?? 'Patient List',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Directory & UHID Search',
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
          // Preserved Refresh action for reuse:
          // AppBarActionButton(
          //   icon: Icons.refresh_rounded,
          //   tooltip: 'Refresh',
          //   onPressed: _refresh,
          // ),
          // const SizedBox(width: 8),
          AppBarActionButton(
            icon: Icons.person_add_rounded,
            tooltip: 'Add Patient',
            isAccent: true,
            onPressed: () {
              HapticUtils.light();
              AddPatientHelper.addPatientSheet(context);
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            color: pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Obx(() {
                    final hasQuery = _searchQuery.value.isNotEmpty;
                    return TextField(
                      controller: _searchController,
                      onChanged: _filterPatients,
                      decoration: InputDecoration(
                        hintText: 'Search by patient name, mobile, UHID...',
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
                                  _filterPatients('');
                                },
                              )
                            : null,
                      ),
                    );
                  }),
                ),
                const SizedBox(width: 10),
                PopupMenuButton<String>(
                  tooltip: 'Filter patients',
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 8,
                  offset: const Offset(0, 48),
                  child: Container(
                    height: 44,
                    width: 44,
                    decoration: BoxDecoration(
                      color: _selectedFilter != null
                          ? scheme.primary
                          : scheme.primary.withValues(
                              alpha: isDark ? 0.18 : 0.1,
                            ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _selectedFilter != null
                            ? scheme.primary
                            : scheme.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: _selectedFilter != null
                          ? Colors.white
                          : scheme.primary,
                    ),
                  ),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'gender',
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 20,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 12),
                          const Text('Gender'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'patient_type',
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.category_outlined,
                            size: 20,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 12),
                          const Text('Patient Type'),
                        ],
                      ),
                    ),
                    if (_selectedFilter != null)
                      PopupMenuItem(
                        value: 'clear',
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.clear_rounded,
                              size: 20,
                              color: scheme.error,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Clear Filter',
                              style: TextStyle(color: scheme.error),
                            ),
                          ],
                        ),
                      ),
                  ],
                  onSelected: (value) {
                    if (value == 'clear') {
                      setState(() {
                        _selectedFilter = null;
                        _selectedFilterValue = null;
                      });
                      _filterPatients(_searchController.text);
                    } else {
                      _showFilterOptions(value);
                    }
                  },
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: pureDark
                ? AppTheme.pureDarkBorderColor
                : scheme.outlineVariant,
          ),
          Expanded(
            child: Obx(() {
              if (_patientController.isLoading.value &&
                  _patientController.adminPatientList.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              final hasActiveFilters =
                  _searchQuery.value.isNotEmpty || _selectedFilter != null;
              final filterLabel = _selectedFilter == 'gender'
                  ? 'Gender: $_selectedFilterValue'
                  : (_selectedFilter == 'patient_type'
                        ? 'Type: $_selectedFilterValue'
                        : null);

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    child: Row(
                      children: [
                        Text(
                          '${_filteredPatients.length} ${_filteredPatients.length == 1 ? 'patient' : 'patients'}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (filterLabel != null) ...[
                          const SizedBox(width: 8),
                          HospitalStatusBadge(
                            label: filterLabel,
                            color: scheme.primary,
                          ),
                        ],
                        const Spacer(),
                        if (hasActiveFilters)
                          TextButton.icon(
                            onPressed: _clearAllFilters,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.close_rounded, size: 15),
                            label: const Text('Reset'),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _filteredPatients.isEmpty
                        ? RefreshIndicator(
                            onRefresh: _refresh,
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                const SizedBox(height: 60),
                                HospitalEmptyState(
                                  icon: Icons.people_outline_rounded,
                                  title: 'No Patients found',
                                  subtitle: hasActiveFilters
                                      ? 'Try clearing your search or demographic filter.'
                                      : 'Add a new patient to start building your directory.',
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
                          )
                        : RefreshIndicator(
                            onRefresh: _refresh,
                            child: ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: _filteredPatients.length,
                              itemBuilder: (context, index) {
                                final patient = Map<String, dynamic>.from(
                                  _filteredPatients[index] as Map,
                                );
                                return _buildPatientCard(
                                  context,
                                  patient,
                                  index: index,
                                  isDark: isDark,
                                  pureDark: pureDark,
                                );
                              },
                            ),
                          ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildPatientCard(
    BuildContext context,
    Map<String, dynamic> patient, {
    required int index,
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final patientId = patient['id'] ?? '';
    final patientName =
        (patient['name'] ??
                '${patient['first_name'] ?? ''} ${patient['surname'] ?? ''}')
            .toString()
            .trim();
    final phone = (patient['phone'] ?? '').toString();
    final globalId = patient['global_patient_id']?.toString() ?? '';
    final regNo = globalId.isNotEmpty
        ? '$globalId (${patient['patient_reg_no'] ?? 'N/A'})'
        : (patient['patient_reg_no'] ?? 'N/A').toString();
    final age = patient['age'] ?? 'N/A';
    final gender = patient['gender'] ?? '';
    final status = patient['status'] == 1 ? 'Active' : 'Inactive';
    final createdAt = patient['created_at'] ?? '';

    final accents = [
      scheme.primary,
      AppTheme.tealAccent,
      AppTheme.tertiaryColor,
      AppTheme.warningColor,
    ];
    final categoryColor = accents[index % accents.length];

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openPatientDetail(context, patient),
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
                      imageUrl: patient['image'],
                      name: patientName,
                      size: 40,
                      backgroundColor: categoryColor.withValues(
                        alpha: isDark ? 0.18 : 0.12,
                      ),
                      foregroundColor: isDark
                          ? Color.lerp(categoryColor, Colors.white, 0.25)
                          : categoryColor,
                      borderColor: categoryColor.withValues(alpha: 0.28),
                      fontSize: 15,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patientName.isNotEmpty ? patientName : 'Patient',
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
                              Icon(
                                Icons.phone_outlined,
                                size: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${phone.isNotEmpty ? phone : 'No phone'} • Age: $age${gender.toString().isNotEmpty ? ' ($gender)' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11.5,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    HospitalStatusBadge(label: status),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: pureDark
                        ? AppTheme.pureDarkBackgroundColor
                        : scheme.surfaceContainerHighest.withValues(
                            alpha: isDark ? 0.5 : 0.45,
                          ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_outlined,
                        size: 13,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Reg: ${createdAt.toString().isNotEmpty ? createdAt.toString().split(' ')[0] : 'N/A'}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          regNo,
                          textAlign: TextAlign.end,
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
                const SizedBox(height: 10),
                Row(
                  children: [
                    // Expanded(
                    //   child: OutlinedButton.icon(
                    //     onPressed: () => _openPatientDetail(context, patient),
                    //     icon: const Icon(Icons.visibility_outlined, size: 14),
                    //     label: const FittedBox(
                    //       fit: BoxFit.scaleDown,
                    //       child: Text(
                    //         'View',
                    //         maxLines: 1,
                    //         style: TextStyle(
                    //           fontSize: 11.5,
                    //           fontWeight: FontWeight.w600,
                    //         ),
                    //       ),
                    //     ),
                    //     style: OutlinedButton.styleFrom(
                    //       minimumSize: const Size(0, 34),
                    //       tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    //       padding: const EdgeInsets.symmetric(
                    //         horizontal: 6,
                    //         vertical: 4,
                    //       ),
                    //       shape: RoundedRectangleBorder(
                    //         borderRadius: BorderRadius.circular(9),
                    //       ),
                    //     ),
                    //   ),
                    // ),
                    // const SizedBox(width: 6),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          HapticUtils.light();
                          AddPatientHelper.addPatientSheet(
                            context,
                            patientData: patient,
                          );
                        },
                        icon: const Icon(Icons.edit_outlined, size: 14),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Edit',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final targetId =
                              (globalId.isNotEmpty
                                      ? globalId
                                      : patientId.toString())
                                  .trim();
                          if (targetId.isEmpty) return;
                          await Get.dialog(
                            const Center(child: CircularProgressIndicator()),
                            barrierDismissible: false,
                          );
                          try {
                            final summary = await _patientController
                                .generateAiSummary(targetId);
                            if (Get.isDialogOpen ?? false) {
                              Get.back();
                            }
                            if (context.mounted) {
                              await showDialog<void>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  backgroundColor: pureDark
                                      ? AppTheme.pureDarkSurfaceColor
                                      : scheme.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    side: BorderSide(
                                      color: pureDark
                                          ? AppTheme.pureDarkBorderColor
                                          : scheme.outlineVariant,
                                    ),
                                  ),
                                  title: Row(
                                    children: [
                                      Icon(
                                        Icons.auto_awesome_rounded,
                                        color: scheme.primary,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'AI Summary: $patientName',
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  content: SingleChildScrollView(
                                    child: summary.isNotEmpty
                                        ? HospitalFormattedSummary(
                                            rawSummary: summary,
                                          )
                                        : const Text('No summary returned.'),
                                  ),
                                  actions: [
                                    FilledButton.tonal(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('Close'),
                                    ),
                                  ],
                                ),
                              );
                            }
                          } catch (e) {
                            if (Get.isDialogOpen ?? false) {
                              Get.back();
                            }
                            Get.snackbar(
                              'AI Summary',
                              e.toString().replaceFirst('Exception: ', ''),
                              snackPosition: SnackPosition.BOTTOM,
                            );
                          }
                        },
                        icon: const Icon(Icons.auto_awesome, size: 14),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'AI',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          HapticUtils.medium();
                          _patientController.deletePatientData(
                            patient['id'].toString(),
                          );
                        },
                        icon: const Icon(Icons.delete_outline, size: 14),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Del',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: scheme.error,
                          side: BorderSide(
                            color: scheme.error.withValues(alpha: 0.45),
                          ),
                          minimumSize: const Size(0, 34),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AddPatientHelper {
  static String? _normalizeGender(dynamic raw) {
    final v = (raw ?? '').toString().trim().toLowerCase();
    if (v == 'male') return 'Male';
    if (v == 'female') return 'Female';
    if (v == 'others' || v == 'other') return 'Others';
    return null;
  }

  static Future<void> addPatientSheet(
    BuildContext context, {
    Map<String, dynamic>? patientData,
  }) {
    final firstNameController = TextEditingController(
      text: (patientData?['first_name'] ?? '').toString(),
    );
    final surnameController = TextEditingController(
      text: (patientData?['surname'] ?? '').toString(),
    );
    final phoneController = TextEditingController(
      text: (patientData?['phone'] ?? '').toString(),
    );
    final emailController = TextEditingController(
      text: (patientData?['email'] ?? '').toString(),
    );
    final dobController = TextEditingController(
      text: (patientData?['dob'] ?? '').toString(),
    );
    final ageController = TextEditingController(
      text: patientData?['age']?.toString() ?? '',
    );
    final regNoController = TextEditingController(
      text: (patientData?['patient_reg_no'] ?? '').toString(),
    );
    final professionController = TextEditingController(
      text: (patientData?['profession'] ?? '').toString(),
    );
    final addressController = TextEditingController(
      text: (patientData?['address'] ?? '').toString(),
    );
    final contactNameController = TextEditingController(
      text: (patientData?['primary_contact_name'] ?? '').toString(),
    );
    final relationshipController = TextEditingController(
      text: (patientData?['relationship'] ?? '').toString(),
    );
    final contactMobileController = TextEditingController(
      text: (patientData?['contact_mobile'] ?? '').toString(),
    );
    var selectedGender = _normalizeGender(patientData?['gender']);
    Uint8List? pickedImageBytes;
    String? pickedImageBase64;
    var photoRemoved = false;
    var submitting = false;
    final isEditing = patientData != null;

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) => StatefulBuilder(
        builder: (sheetCtx, setModalState) {
          final theme = Theme.of(sheetCtx);
          final scheme = theme.colorScheme;
          final isDark = theme.brightness == Brightness.dark;
          final pureDark =
              (Get.isRegistered<ThemeController>() &&
                  Get.find<ThemeController>().isPureDark) ||
              theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
          final sheetBg = pureDark
              ? AppTheme.pureDarkSurfaceColor
              : scheme.surface;
          final sectionBg = pureDark
              ? AppTheme.pureDarkContainerHigh
              : scheme.surfaceContainerHighest.withValues(
                  alpha: isDark ? 0.35 : 0.32,
                );
          final fieldFill = pureDark
              ? AppTheme.pureDarkBackgroundColor
              : scheme.surface;
          final borderColor = pureDark
              ? AppTheme.pureDarkBorderColor
              : scheme.outlineVariant;
          final inputTextStyle = theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          );

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
            ),
            child: SafeArea(
              top: false,
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetCtx).size.height * 0.9,
                ),
                decoration: BoxDecoration(
                  color: sheetBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  border: Border(top: BorderSide(color: borderColor)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: borderColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    // Pinned modal header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(
                                alpha: isDark ? 0.18 : 0.1,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              isEditing
                                  ? Icons.edit_note_rounded
                                  : Icons.person_add_alt_1_rounded,
                              color: scheme.primary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEditing ? 'Edit Patient' : 'Add Patient',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  isEditing
                                      ? 'Update demographics, contact & emergency info'
                                      : 'Register a new patient profile & UHID',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () => Navigator.pop(sheetCtx),
                            style: IconButton.styleFrom(
                              backgroundColor: sectionBg,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.close_rounded, size: 19),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, thickness: 0.8, color: borderColor),
                    // Scrollable sectioned fields
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: ProfilePhotoPicker(
                                displayName:
                                    '${firstNameController.text.trim()} ${surnameController.text.trim()}'
                                        .trim(),
                                existingImageUrl: patientData?['image']
                                    ?.toString(),
                                pickedBytes: pickedImageBytes,
                                removed: photoRemoved,
                                size: 80,
                                onImagePicked: (bytes, b64) {
                                  setModalState(() {
                                    pickedImageBytes = bytes;
                                    pickedImageBase64 = b64;
                                    photoRemoved = false;
                                  });
                                },
                                onImageRemoved: () {
                                  setModalState(() {
                                    pickedImageBytes = null;
                                    pickedImageBase64 = null;
                                    photoRemoved = true;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildSheetSection(
                              sheetCtx,
                              title: 'Patient Identity',
                              icon: Icons.badge_outlined,
                              sectionBg: sectionBg,
                              borderColor: borderColor,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildFormField(
                                        sheetCtx,
                                        'First Name',
                                        isRequired: true,
                                        child: TextField(
                                          style: inputTextStyle,
                                          textCapitalization:
                                              TextCapitalization.words,
                                          controller: firstNameController,
                                          decoration: _getInputDecoration(
                                            sheetCtx,
                                            hint: 'First name',
                                            fillColor: fieldFill,
                                            borderColor: borderColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _buildFormField(
                                        sheetCtx,
                                        'Last Name',
                                        isRequired: true,
                                        child: TextField(
                                          style: inputTextStyle,
                                          textCapitalization:
                                              TextCapitalization.words,
                                          controller: surnameController,
                                          decoration: _getInputDecoration(
                                            sheetCtx,
                                            hint: 'Last name',
                                            fillColor: fieldFill,
                                            borderColor: borderColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                _buildFormField(
                                  sheetCtx,
                                  'Date of Birth',
                                  isRequired: true,
                                  child: TextField(
                                    style: inputTextStyle,
                                    controller: dobController,
                                    decoration: _getInputDecoration(
                                      sheetCtx,
                                      hint: 'YYYY-MM-DD',
                                      icon: Icons.calendar_today_outlined,
                                      fillColor: fieldFill,
                                      borderColor: borderColor,
                                    ),
                                    readOnly: true,
                                    onTap: () async {
                                      final initial =
                                          DateTime.tryParse(
                                            dobController.text.trim(),
                                          ) ??
                                          DateTime(1995);
                                      final now = DateTime.now();
                                      final pickedDate = await showDatePicker(
                                        context: sheetCtx,
                                        initialDate: initial.isAfter(now)
                                            ? now
                                            : initial,
                                        firstDate: DateTime(1900),
                                        lastDate: now,
                                      );
                                      if (pickedDate != null) {
                                        final computedAge =
                                            AppConstants.calculateAgeFromDob(
                                              pickedDate,
                                            );
                                        setModalState(() {
                                          dobController.text =
                                              '${pickedDate.year}-${pickedDate.month.toString().padLeft(2, '0')}-${pickedDate.day.toString().padLeft(2, '0')}';
                                          ageController.text = '$computedAge';
                                        });
                                      }
                                    },
                                  ),
                                ),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildFormField(
                                        sheetCtx,
                                        'Age',
                                        isRequired: true,
                                        child: TextField(
                                          style: inputTextStyle,
                                          controller: ageController,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                            LengthLimitingTextInputFormatter(3),
                                          ],
                                          decoration: _getInputDecoration(
                                            sheetCtx,
                                            hint: 'Years',
                                            fillColor: fieldFill,
                                            borderColor: borderColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      flex: 2,
                                      child: _buildFormField(
                                        sheetCtx,
                                        'Gender',
                                        isRequired: true,
                                        child: DropdownButtonFormField<String>(
                                          style: inputTextStyle,
                                          isExpanded: true,
                                          initialValue: selectedGender,
                                          decoration: _getInputDecoration(
                                            sheetCtx,
                                            hint: 'Select gender',
                                            fillColor: fieldFill,
                                            borderColor: borderColor,
                                          ),
                                          items:
                                              const ['Male', 'Female', 'Others']
                                                  .map(
                                                    (e) => DropdownMenuItem(
                                                      value: e,
                                                      child: Text(e),
                                                    ),
                                                  )
                                                  .toList(),
                                          onChanged: (value) {
                                            setModalState(
                                              () => selectedGender = value,
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                _buildFormField(
                                  sheetCtx,
                                  'Registration Number',
                                  isRequired: true,
                                  marginBottom: 0,
                                  child: TextField(
                                    style: inputTextStyle,
                                    controller: regNoController,
                                    decoration: _getInputDecoration(
                                      sheetCtx,
                                      hint: 'Auto generated if left empty',
                                      icon: Icons.tag_rounded,
                                      fillColor: fieldFill,
                                      borderColor: borderColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildSheetSection(
                              sheetCtx,
                              title: 'Contact & Demographics',
                              icon: Icons.contact_phone_outlined,
                              sectionBg: sectionBg,
                              borderColor: borderColor,
                              children: [
                                _buildFormField(
                                  sheetCtx,
                                  'Mobile Number',
                                  isRequired: true,
                                  child: TextField(
                                    style: inputTextStyle,
                                    controller: phoneController,
                                    keyboardType: TextInputType.phone,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(10),
                                    ],
                                    maxLength: 10,
                                    decoration: _getInputDecoration(
                                      sheetCtx,
                                      hint: '10-digit mobile number',
                                      icon: Icons.phone_outlined,
                                      fillColor: fieldFill,
                                      borderColor: borderColor,
                                    ),
                                  ),
                                ),
                                _buildFormField(
                                  sheetCtx,
                                  'Email',
                                  child: TextField(
                                    style: inputTextStyle,
                                    keyboardType: TextInputType.emailAddress,
                                    controller: emailController,
                                    decoration: _getInputDecoration(
                                      sheetCtx,
                                      hint: 'patient@email.com',
                                      icon: Icons.email_outlined,
                                      fillColor: fieldFill,
                                      borderColor: borderColor,
                                    ),
                                  ),
                                ),
                                _buildFormField(
                                  sheetCtx,
                                  'Profession',
                                  child: TextField(
                                    style: inputTextStyle,
                                    controller: professionController,
                                    decoration: _getInputDecoration(
                                      sheetCtx,
                                      hint: 'Occupation / profession',
                                      icon: Icons.work_outline_rounded,
                                      fillColor: fieldFill,
                                      borderColor: borderColor,
                                    ),
                                  ),
                                ),
                                _buildFormField(
                                  sheetCtx,
                                  'Address',
                                  marginBottom: 0,
                                  child: TextField(
                                    style: inputTextStyle,
                                    controller: addressController,
                                    maxLines: 2,
                                    decoration: _getInputDecoration(
                                      sheetCtx,
                                      hint: 'Residential street, area & city',
                                      icon: Icons.location_on_outlined,
                                      fillColor: fieldFill,
                                      borderColor: borderColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildSheetSection(
                              sheetCtx,
                              title: 'Emergency Contact',
                              icon: Icons.contact_emergency_outlined,
                              sectionBg: sectionBg,
                              borderColor: borderColor,
                              children: [
                                _buildFormField(
                                  sheetCtx,
                                  'Emergency Contact Name',
                                  child: TextField(
                                    style: inputTextStyle,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    controller: contactNameController,
                                    decoration: _getInputDecoration(
                                      sheetCtx,
                                      hint: 'Full name of contact',
                                      icon: Icons.person_outline_rounded,
                                      fillColor: fieldFill,
                                      borderColor: borderColor,
                                    ),
                                  ),
                                ),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildFormField(
                                        sheetCtx,
                                        'Relationship',
                                        marginBottom: 0,
                                        child: TextField(
                                          style: inputTextStyle,
                                          controller: relationshipController,
                                          decoration: _getInputDecoration(
                                            sheetCtx,
                                            hint: 'Spouse / Parent',
                                            fillColor: fieldFill,
                                            borderColor: borderColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _buildFormField(
                                        sheetCtx,
                                        'Emergency Mobile',
                                        marginBottom: 0,
                                        child: TextField(
                                          style: inputTextStyle,
                                          controller: contactMobileController,
                                          keyboardType: TextInputType.phone,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                            LengthLimitingTextInputFormatter(
                                              10,
                                            ),
                                          ],
                                          decoration: _getInputDecoration(
                                            sheetCtx,
                                            hint: '10-digit mobile',
                                            fillColor: fieldFill,
                                            borderColor: borderColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Pinned modal footer actions
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      decoration: BoxDecoration(
                        color: sheetBg,
                        border: Border(top: BorderSide(color: borderColor)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: submitting
                                  ? null
                                  : () => Navigator.pop(sheetCtx),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                side: BorderSide(color: borderColor),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: submitting
                                  ? null
                                  : () async {
                                      final phoneErr =
                                          AppConstants.validateFixedDigits(
                                            phoneController.text,
                                            length: 10,
                                            label: 'Mobile number',
                                          );
                                      if (phoneErr != null) {
                                        Get.snackbar(
                                          'Validation',
                                          phoneErr,
                                          snackPosition: SnackPosition.BOTTOM,
                                        );
                                        return;
                                      }
                                      setModalState(() => submitting = true);
                                      final parsedAge = int.tryParse(
                                        ageController.text.trim(),
                                      );
                                      final updatedData = <String, dynamic>{
                                        if (patientData != null)
                                          'id': patientData['id'],
                                        'first_name': firstNameController.text
                                            .trim(),
                                        'surname': surnameController.text
                                            .trim(),
                                        'phone': phoneController.text.trim(),
                                        'email': emailController.text.trim(),
                                        if (dobController.text
                                            .trim()
                                            .isNotEmpty)
                                          'dob': dobController.text.trim(),
                                        if (parsedAge != null) 'age': parsedAge,
                                        'gender': selectedGender,
                                        'patient_reg_no': regNoController.text
                                            .trim(),
                                        'profession': professionController.text
                                            .trim(),
                                        'address': addressController.text
                                            .trim(),
                                        'primary_contact_name':
                                            contactNameController.text.trim(),
                                        'relationship': relationshipController
                                            .text
                                            .trim(),
                                        'contact_mobile':
                                            contactMobileController.text.trim(),
                                        if (pickedImageBase64 != null)
                                          'image': pickedImageBase64
                                        else if (!photoRemoved &&
                                            (patientData?['image'] ?? '')
                                                .toString()
                                                .trim()
                                                .isNotEmpty)
                                          'image': patientData!['image']
                                              .toString()
                                              .trim(),
                                      };
                                      final patientController =
                                          Get.find<AdminPatientController>();

                                      final ok = patientData != null
                                          ? await patientController
                                                .updatePatientData(updatedData)
                                          : await patientController
                                                .addPatientData(updatedData);
                                      if (ok && sheetCtx.mounted) {
                                        Navigator.pop(sheetCtx);
                                      } else if (sheetCtx.mounted) {
                                        setModalState(() => submitting = false);
                                      }
                                    },
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: submitting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      isEditing
                                          ? Icons.check_rounded
                                          : Icons.person_add_rounded,
                                      size: 18,
                                    ),
                              label: Text(
                                isEditing ? 'Update' : 'Submit',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      firstNameController.dispose();
      surnameController.dispose();
      phoneController.dispose();
      emailController.dispose();
      dobController.dispose();
      ageController.dispose();
      regNoController.dispose();
      professionController.dispose();
      addressController.dispose();
      contactNameController.dispose();
      relationshipController.dispose();
      contactMobileController.dispose();
    });
  }

  static Widget _buildSheetSection(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color sectionBg,
    required Color borderColor,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: sectionBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: scheme.primary),
              const SizedBox(width: 7),
              Text(
                title.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  static Widget _buildFormField(
    BuildContext context,
    String title, {
    required Widget child,
    bool isRequired = false,
    double marginBottom = 12,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: marginBottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: RichText(
              text: TextSpan(
                text: title,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                children: [
                  if (isRequired)
                    TextSpan(
                      text: ' *',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  static InputDecoration _getInputDecoration(
    BuildContext context, {
    String? hint,
    IconData? icon,
    Color? fillColor,
    Color? borderColor,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final resolvedBorder = borderColor ?? scheme.outlineVariant;
    return InputDecoration(
      hintText: hint,
      counterText: '',
      hintStyle: hint != null
          ? TextStyle(
              color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            )
          : null,
      prefixIcon: icon != null
          ? Icon(icon, size: 18, color: scheme.onSurfaceVariant)
          : null,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: resolvedBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: resolvedBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
      filled: true,
      fillColor: fillColor ?? scheme.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }
}
