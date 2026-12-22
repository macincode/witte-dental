import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/core/utils/treatment_formatter.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_doctor_controller.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/phase2/presentation/widgets/doctor_credentials_sheet.dart';
import 'package:witte_dental_pms/features/shared/widgets/app_avatar.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

class DoctorlistManagement extends StatefulWidget {
  const DoctorlistManagement({super.key});

  @override
  State<DoctorlistManagement> createState() => _DoctorlistManagementState();
}

class _DoctorlistManagementState extends State<DoctorlistManagement> {
  final AdminDoctorController _doctorController = Get.put(
    AdminDoctorController(),
  );
  final TextEditingController _searchController = TextEditingController();
  final RxList<dynamic> _filteredDoctors = <dynamic>[].obs;
  final RxString _searchQuery = ''.obs;
  String? _selectedFilter;
  String? _selectedFilterValue;
  String _selectedDepartment = 'All';
  int? _statusFilter;
  bool _showDepartmentBar = false;
  String _screenTitle = 'Doctor List';
  late final Worker _doctorListWorker;
  Worker? _hospitalSwitchWorker;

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
      if (args['showDepartments'] == true) {
        _showDepartmentBar = true;
      }
    }
    _doctorListWorker = ever(_doctorController.adminDoctorList, (_) {
      if (mounted) _filterDoctors(_searchController.text);
    });
    if (Get.isRegistered<AuthController>()) {
      _hospitalSwitchWorker = ever(
        Get.find<AuthController>().hospitalSwitchVersion,
        (_) {
          if (!mounted) return;
          _doctorController.loadDepartments();
          _doctorController.getDoctorListData().then((_) {
            if (mounted) _filterDoctors(_searchController.text);
          });
        },
      );
    }
    _filterDoctors(_searchController.text);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _doctorController.loadDepartments();
      _doctorController.getDoctorListData().then((_) {
        if (mounted) _filterDoctors(_searchController.text);
      });
    });
  }

  void _openDoctorDetail(BuildContext context, Map<String, dynamic> doctor) {
    final doctorName = formatDoctorName(
      doctor['name'] ??
          '${doctor['first_name'] ?? ''} ${doctor['surname'] ?? ''}',
    );
    final isActive = doctor['status'] == 1;

    HospitalDetailSheet.show(
      context,
      title: doctorName,
      subtitle: (doctor['department_name'] ?? 'General Dentistry').toString(),
      badge: isActive ? 'Active' : 'Inactive',
      icon: Icons.medical_services_rounded,
      imageUrl: doctor['image']?.toString(),
      fields: [
        HospitalDetailField(
          label: 'Employee Number',
          value: (doctor['employee_number'] ?? 'N/A').toString(),
          icon: Icons.badge_outlined,
        ),
        HospitalDetailField(
          label: 'Specialist',
          value: (doctor['specialist'] ?? '').toString(),
          icon: Icons.star_outline_rounded,
        ),
        HospitalDetailField(
          label: 'Qualification',
          value: (doctor['qualification'] ?? '').toString(),
          icon: Icons.school_outlined,
        ),
        HospitalDetailField(
          label: 'Mobile Number',
          value: (doctor['phone'] ?? '').toString(),
          icon: Icons.phone_rounded,
        ),
        HospitalDetailField(
          label: 'Email Address',
          value: (doctor['email'] ?? '').toString(),
          icon: Icons.email_outlined,
        ),
        HospitalDetailField(
          label: 'Gender',
          value: (doctor['gender'] ?? '').toString(),
          icon: Icons.wc_rounded,
        ),
        HospitalDetailField(
          label: 'Experience',
          value: (doctor['experience'] ?? '').toString().trim().isNotEmpty
              ? '${doctor['experience']} yrs'
              : '',
          icon: Icons.work_history_outlined,
        ),
        HospitalDetailField(
          label: 'Address',
          value: (doctor['address'] ?? '').toString(),
          icon: Icons.location_on_outlined,
        ),
      ],
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            DoctorCredentialsSheet.show(
              context,
              doctor: doctor,
              onUpdated: _doctorController.getDoctorListData,
            );
          },
          icon: const Icon(Icons.verified_user_outlined, size: 18),
          label: const Text('Credentials'),
        ),
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            AddDoctorHelper.addDoctorSheet(context, doctorData: doctor);
          },
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('Edit Doctor'),
        ),
      ],
    );
  }

  void _filterDoctors(String query) {
    _searchQuery.value = query;
    var doctors = _doctorController.adminDoctorList.toList();

    if (_statusFilter != null) {
      doctors = doctors
          .where((doctor) => (doctor as Map)['status'] == _statusFilter)
          .toList();
    }

    if (_selectedDepartment != 'All') {
      doctors = doctors.where((doctor) {
        final dept = ((doctor as Map)['department_name'] ?? '').toString();
        return dept == _selectedDepartment;
      }).toList();
    }

    if (_selectedFilter != null && _selectedFilterValue != null) {
      doctors = doctors.where((doctor) {
        return (doctor as Map)[_selectedFilter] == _selectedFilterValue;
      }).toList();
    }

    if (query.isEmpty) {
      _filteredDoctors.value = doctors;
    } else {
      _filteredDoctors.value = doctors.where((doctor) {
        final doc = doctor as Map;
        final name =
            (doc['name'] ??
                    '${doc['first_name'] ?? ''} ${doc['surname'] ?? ''}')
                .toString()
                .trim()
                .toLowerCase();
        final phone = (doc['phone'] ?? '').toString().toLowerCase();
        final spec = (doc['specialist'] ?? '').toString().toLowerCase();
        final dept = (doc['department_name'] ?? '').toString().toLowerCase();
        final empNo = (doc['employee_number'] ?? '').toString().toLowerCase();
        final searchLower = query.toLowerCase();
        return name.contains(searchLower) ||
            phone.contains(searchLower) ||
            spec.contains(searchLower) ||
            dept.contains(searchLower) ||
            empNo.contains(searchLower);
      }).toList();
    }
  }

  void _clearAllFilters() {
    _searchController.clear();
    setState(() {
      _selectedFilter = null;
      _selectedFilterValue = null;
      _selectedDepartment = 'All';
      _statusFilter = null;
    });
    _filterDoctors('');
  }

  Future<void> _refresh() async {
    HapticUtils.light();
    await Future.wait([
      _doctorController.getDoctorListData(),
      _doctorController.loadDepartments(),
    ]);
    if (mounted) _filterDoctors(_searchController.text);
  }

  String _filterLabel(String key) {
    switch (key) {
      case 'qualification':
        return 'Qualification';
      case 'specialist':
        return 'Specialist';
      case 'department_name':
        return 'Department';
      default:
        return 'Filter';
    }
  }

  Future<void> _showFilterOptions(String filterType) async {
    HapticUtils.selection();
    final values =
        _doctorController.adminDoctorList
            .map((d) => (d as Map)[filterType]?.toString().trim() ?? '')
            .where((v) => v.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final label = _filterLabel(filterType);

    final selectedValue = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(
                'Filter by $label',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (values.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Text(
                  'No $label options available',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: values.length,
                  itemBuilder: (_, idx) {
                    final value = values[idx];
                    final isSelected =
                        _selectedFilter == filterType &&
                        _selectedFilterValue == value;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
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
                        tileColor: isSelected
                            ? scheme.primary.withValues(alpha: 0.1)
                            : (pureDark
                                  ? AppTheme.pureDarkContainerHigh
                                  : scheme.surface),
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
      _filterDoctors(_searchController.text);
    }
  }

  @override
  void dispose() {
    _hospitalSwitchWorker?.dispose();
    _doctorListWorker.dispose();
    _searchController.dispose();
    super.dispose();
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
        actions: [
          AppBarActionButton(
            tooltip: _showDepartmentBar
                ? 'Hide Departments'
                : 'Filter by Department',
            icon: _showDepartmentBar
                ? Icons.local_hospital_rounded
                : Icons.local_hospital_outlined,
            isAccent: _showDepartmentBar,
            onPressed: () {
              HapticUtils.selection();
              setState(() => _showDepartmentBar = !_showDepartmentBar);
            },
          ),
          const SizedBox(width: 6),
          // Preserved Refresh action for reuse:
          // AppBarActionButton(
          //   icon: Icons.refresh_rounded,
          //   tooltip: 'Refresh',
          //   onPressed: _refresh,
          // ),
          // const SizedBox(width: 6),
          AppBarActionButton(
            icon: Icons.person_add_rounded,
            tooltip: 'Add Doctor',
            isAccent: true,
            onPressed: () {
              HapticUtils.light();
              AddDoctorHelper.addDoctorSheet(context);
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
                      onChanged: _filterDoctors,
                      decoration: InputDecoration(
                        hintText: 'Search by doctor name, mobile, specialty...',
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
                                  _filterDoctors('');
                                },
                              )
                            : null,
                      ),
                    );
                  }),
                ),
                const SizedBox(width: 10),
                PopupMenuButton<String>(
                  tooltip: 'Filter doctors',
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
                      value: 'qualification',
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.school_outlined,
                            size: 20,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 12),
                          const Text('Qualification'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'specialist',
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.medical_services_outlined,
                            size: 20,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 12),
                          const Text('Specialist'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'department_name',
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.local_hospital_outlined,
                            size: 20,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 12),
                          const Text('Department'),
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
                      _filterDoctors(_searchController.text);
                    } else {
                      _showFilterOptions(value);
                    }
                  },
                ),
              ],
            ),
          ),
          if (_showDepartmentBar ||
              _selectedDepartment != 'All' ||
              _statusFilter != null ||
              _selectedFilter != null)
            ColoredBox(
              color: cardColor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_statusFilter != null || _selectedFilter != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (_statusFilter != null)
                            InputChip(
                              label: Text(
                                _statusFilter == 1
                                    ? 'Status: Active'
                                    : 'Status: Inactive',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              deleteIcon: const Icon(
                                Icons.close_rounded,
                                size: 15,
                              ),
                              onDeleted: () {
                                setState(() => _statusFilter = null);
                                _filterDoctors(_searchController.text);
                              },
                            ),
                          if (_selectedFilter != null &&
                              _selectedFilterValue != null)
                            InputChip(
                              label: Text(
                                '${_filterLabel(_selectedFilter!)}: $_selectedFilterValue',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              deleteIcon: const Icon(
                                Icons.close_rounded,
                                size: 15,
                              ),
                              onDeleted: () {
                                setState(() {
                                  _selectedFilter = null;
                                  _selectedFilterValue = null;
                                });
                                _filterDoctors(_searchController.text);
                              },
                            ),
                        ],
                      ),
                    ),
                  if (_showDepartmentBar || _selectedDepartment != 'All')
                    Obx(() {
                      final apiDepts = _doctorController.departments
                          .map(
                            (d) =>
                                (d['title'] ??
                                        d['department_name'] ??
                                        d['name'] ??
                                        '')
                                    .toString()
                                    .trim(),
                          )
                          .where((s) => s.isNotEmpty);
                      final doctorDepts = _doctorController.adminDoctorList
                          .map(
                            (d) => ((d as Map)['department_name'] ?? '')
                                .toString()
                                .trim(),
                          )
                          .where((s) => s.isNotEmpty);
                      final deptOptions = <String>{
                        'All',
                        ...apiDepts,
                        ...doctorDepts,
                      }.toList();

                      int countFor(String dept) {
                        final base = _statusFilter == null
                            ? _doctorController.adminDoctorList
                            : _doctorController.adminDoctorList
                                  .where(
                                    (d) =>
                                        (d as Map)['status'] == _statusFilter,
                                  )
                                  .toList();
                        if (dept == 'All') return base.length;
                        return base
                            .where(
                              (d) =>
                                  ((d as Map)['department_name'] ?? '')
                                      .toString()
                                      .trim() ==
                                  dept,
                            )
                            .length;
                      }

                      return SizedBox(
                        height: 46,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          itemCount: deptOptions.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final dept = deptOptions[idx];
                            final selected = _selectedDepartment == dept;
                            return ChoiceChip(
                              label: Text('$dept (${countFor(dept)})'),
                              selected: selected,
                              showCheckmark: false,
                              backgroundColor: cardColor,
                              selectedColor: scheme.primary.withValues(
                                alpha: isDark ? 0.22 : 0.14,
                              ),
                              side: BorderSide(
                                color: selected ? scheme.primary : borderColor,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              onSelected: (_) {
                                HapticUtils.selection();
                                setState(() => _selectedDepartment = dept);
                                _filterDoctors(_searchController.text);
                              },
                            );
                          },
                        ),
                      );
                    }),
                ],
              ),
            ),
          Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.45),
          ),
          Expanded(
            child: Obx(() {
              if (_doctorController.isLoading.value &&
                  _doctorController.adminDoctorList.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              final hasActiveFilters =
                  _searchQuery.value.isNotEmpty ||
                  _selectedFilter != null ||
                  _statusFilter != null ||
                  _selectedDepartment != 'All';
              if (_filteredDoctors.isEmpty) {
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 60),
                      HospitalEmptyState(
                        icon: Icons.medical_services_outlined,
                        title: 'No Doctors found',
                        subtitle: hasActiveFilters
                            ? 'Try clearing your search, status, or department filter.'
                            : 'Add a doctor to start managing schedules & credentials.',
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
                onRefresh: _refresh,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: _filteredDoctors.length,
                  itemBuilder: (context, index) {
                    final doctor = Map<String, dynamic>.from(
                      _filteredDoctors[index] as Map,
                    );
                    return _buildDoctorCard(
                      context,
                      doctor,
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

  Widget _buildDoctorCard(
    BuildContext context,
    Map<String, dynamic> doctor, {
    required int index,
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rawName =
        (doctor['name'] ??
                '${doctor['first_name'] ?? ''} ${doctor['surname'] ?? ''}')
            .toString()
            .trim();
    final doctorName = rawName.isNotEmpty
        ? formatDoctorName(rawName)
        : 'Doctor';
    final phone = (doctor['phone'] ?? '').toString().trim();
    final department = (doctor['department_name'] ?? 'General Dentistry')
        .toString()
        .trim();
    final specialist = (doctor['specialist'] ?? '').toString().trim();
    final qualification = (doctor['qualification'] ?? '').toString().trim();
    final employeeNumber = (doctor['employee_number'] ?? 'N/A')
        .toString()
        .trim();
    final status = doctor['status'] == 1 ? 'Active' : 'Inactive';
    final isLocked = doctor['bookable'] == false;
    final expiringCount =
        int.tryParse('${doctor['expiring_credentials_count'] ?? 0}') ?? 0;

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
            _openDoctorDetail(context, doctor);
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
                      imageUrl: doctor['image'],
                      name: doctorName,
                      size: 42,
                      backgroundColor: accent.withValues(
                        alpha: isDark ? 0.18 : 0.12,
                      ),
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
                            doctorName,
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
                                  phone.isNotEmpty ? phone : 'No phone',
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
                if (isLocked || expiringCount > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (isLocked ? scheme.error : AppTheme.warningColor)
                          .withValues(alpha: isDark ? 0.16 : 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: (isLocked ? scheme.error : AppTheme.warningColor)
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isLocked
                              ? Icons.lock_outline_rounded
                              : Icons.warning_amber_rounded,
                          size: 14,
                          color: isLocked
                              ? scheme.error
                              : AppTheme.warningColor,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isLocked
                                ? 'Locked: ${doctor['lock_reason'] ?? 'Expired Credential'}'
                                : '$expiringCount Credential Expiring Soon',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: isLocked
                                  ? scheme.error
                                  : (isDark
                                        ? const Color(0xFFFBBF24)
                                        : AppTheme.warningColor),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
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
                      Row(
                        children: [
                          const Icon(
                            Icons.local_hospital_outlined,
                            size: 13.5,
                            color: AppTheme.tealAccent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              department,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            employeeNumber,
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
                      if (qualification.isNotEmpty ||
                          specialist.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            if (qualification.isNotEmpty)
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'Qual: ',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                              fontWeight: FontWeight.w500,
                                            ),
                                      ),
                                      TextSpan(
                                        text: qualification,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurface,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            if (qualification.isNotEmpty &&
                                specialist.isNotEmpty)
                              const SizedBox(width: 10),
                            if (specialist.isNotEmpty)
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'Spec: ',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                              fontWeight: FontWeight.w500,
                                            ),
                                      ),
                                      TextSpan(
                                        text: specialist,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurface,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                // const SizedBox(height: 10),
                // SizedBox(
                //   width: double.infinity,
                //   child: FilledButton.icon(
                //     onPressed: () {
                //       HapticUtils.light();
                //       AddDoctorHelper.addDoctorSheet(
                //         context,
                //         doctorData: doctor,
                //       );
                //     },
                //     icon: const Icon(Icons.edit_outlined, size: 15),
                //     label: const Text(
                //       'Edit Doctor',
                //       style: TextStyle(
                //         fontSize: 12.5,
                //         fontWeight: FontWeight.w600,
                //       ),
                //     ),
                //     style: FilledButton.styleFrom(
                //       minimumSize: const Size(0, 38),
                //       tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                //       shape: RoundedRectangleBorder(
                //         borderRadius: BorderRadius.circular(10),
                //       ),
                //     ),
                //   ),
                // ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AddDoctorHelper {
  static void addDoctorSheet(
    BuildContext context, {
    Map<String, dynamic>? doctorData,
  }) {
    final firstNameController = TextEditingController(
      text: (doctorData?['first_name'] ?? doctorData?['name'] ?? '').toString(),
    );
    final surnameController = TextEditingController(
      text: (doctorData?['surname'] ?? '').toString(),
    );
    final phoneController = TextEditingController(
      text: (doctorData?['phone'] ?? '').toString(),
    );
    final qualificationController = TextEditingController(
      text: (doctorData?['qualification'] ?? '').toString(),
    );
    final consultationFeeController = TextEditingController(
      text: doctorData?['consultation_fee']?.toString() ?? '',
    );
    final specialistController = TextEditingController(
      text: (doctorData?['specialist'] ?? '').toString(),
    );
    final emailController = TextEditingController(
      text: (doctorData?['email'] ?? '').toString(),
    );
    final dobController = TextEditingController(
      text: (doctorData?['dob'] ?? '').toString(),
    );
    final ageController = TextEditingController(
      text: doctorData?['age']?.toString() ?? '',
    );
    final aadharController = TextEditingController(
      text: (doctorData?['aadhar_number'] ?? '').toString(),
    );
    final addressController = TextEditingController(
      text: (doctorData?['address'] ?? '').toString(),
    );
    final practicingController = TextEditingController(
      text: (doctorData?['currently_practicing'] ?? '').toString(),
    );
    final experienceController = TextEditingController(
      text: (doctorData?['experience'] ?? '').toString(),
    );
    final awardsController = TextEditingController(
      text: (doctorData?['awards_achievements'] ?? '').toString(),
    );
    final journeyController = TextEditingController(
      text: (doctorData?['journey'] ?? '').toString(),
    );
    final passwordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final doctorCtrl = Get.find<AdminDoctorController>();
    if (doctorCtrl.departments.isEmpty) {
      doctorCtrl.loadDepartments();
    }
    var selectedDepartmentId =
        doctorData?['department_id']?.toString() ??
        (doctorCtrl.departments.isNotEmpty
            ? doctorCtrl.departments.first['id']?.toString() ?? '1'
            : '1');
    var selectedGender = doctorData?['gender']?.toString();
    Uint8List? pickedImageBytes;
    String? pickedImageBase64;
    var photoRemoved = false;
    var submitting = false;
    var showPassword = false;
    var showConfirmPassword = false;
    final isEdit = doctorData != null;
    final needsPassword = doctorData == null || doctorData.isEmpty;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final theme = Theme.of(ctx);
          final scheme = theme.colorScheme;
          final fieldStyle = theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
          );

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
            final consultationFee =
                int.tryParse(consultationFeeController.text.trim()) ?? 0;
            if (consultationFee < 1) {
              Get.snackbar(
                'Validation Error',
                'Enter a consultation fee greater than zero.',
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
            final deptId = doctorCtrl.departments.isNotEmpty
                ? (doctorCtrl.departments.any(
                        (d) => d['id']?.toString() == selectedDepartmentId,
                      )
                      ? selectedDepartmentId
                      : doctorCtrl.departments.first['id'].toString())
                : selectedDepartmentId;

            if (isEdit) {
              final updatedData = {
                'id': doctorData['id'],
                'name': fullName,
                'first_name': firstNameController.text.trim(),
                'surname': surnameController.text.trim(),
                'department_id': deptId,
                'consultation_fee': consultationFee,
                'phone': phoneController.text.trim(),
                'qualification': qualificationController.text.trim(),
                'specialist': specialistController.text.trim(),
                'email': emailController.text.trim(),
                'dob': dobController.text.trim(),
                'age':
                    int.tryParse(ageController.text.trim()) ??
                    ageController.text.trim(),
                'gender': selectedGender,
                'aadhar_number': aadharController.text.trim(),
                'address': addressController.text.trim(),
                'currently_practicing': practicingController.text.trim(),
                'experience': experienceController.text.trim(),
                'awards_achievements': awardsController.text.trim(),
                'journey': journeyController.text.trim(),
                if (pickedImageBase64 != null)
                  'image': pickedImageBase64
                else if (!photoRemoved &&
                    (doctorData['image'] ?? '').toString().trim().isNotEmpty)
                  'image': doctorData['image'].toString().trim(),
              };

              final ok = await doctorCtrl.updateDoctorData(updatedData);
              if (ok && ctx.mounted) {
                Navigator.pop(ctx);
              } else if (ctx.mounted) {
                setModalState(() => submitting = false);
              }
            } else {
              final addData = {
                'name': fullName,
                'first_name': firstNameController.text.trim(),
                'surname': surnameController.text.trim(),
                'phone': phoneController.text.trim(),
                'qualification': qualificationController.text.trim(),
                'specialist': specialistController.text.trim(),
                'department_id': deptId,
                'consultation_fee': consultationFee,
                'email': emailController.text.trim(),
                'dob': dobController.text.trim(),
                'age':
                    int.tryParse(ageController.text.trim()) ??
                    ageController.text.trim(),
                'gender': selectedGender,
                'aadhar_number': aadharController.text.trim(),
                'address': addressController.text.trim(),
                'currently_practicing': practicingController.text.trim(),
                'experience': experienceController.text.trim(),
                'awards_achievements': awardsController.text.trim(),
                'journey': journeyController.text.trim(),
                'password': passwordController.text,
                'confirm_password': confirmPasswordController.text,
                if (pickedImageBase64 != null) 'image': pickedImageBase64,
              };
              final ok = await doctorCtrl.addDoctorData(addData);
              if (ok && ctx.mounted) {
                Navigator.pop(ctx);
              } else if (ctx.mounted) {
                setModalState(() => submitting = false);
              }
            }
          }

          return HospitalFormSheetScaffold(
            title: isEdit ? 'Edit Doctor' : 'Add Doctor',
            subtitle: 'Clinical profile, department & consultation fee',
            icon: Icons.medical_services_rounded,
            submitLabel: isEdit ? 'Update Doctor' : 'Add Doctor',
            isSubmitting: submitting,
            onSubmit: submitForm,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: ProfilePhotoPicker(
                    displayName:
                        '${firstNameController.text.trim()} ${surnameController.text.trim()}'
                            .trim(),
                    existingImageUrl: doctorData?['image']?.toString(),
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
                const HospitalFormSectionHeader(
                  title: 'Basic Information',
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
                          hintText: 'Dr. Priya',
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
                          labelText: 'Last Name *',
                          hintText: 'Menon',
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
                    labelText: 'Mobile Number (10 digits) *',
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
                    labelText: 'Email Address *',
                    hintText: 'doctor@clinic.com',
                    prefixIcon: Icons.email_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: dobController,
                        style: fieldStyle,
                        readOnly: true,
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'Date of Birth *',
                          hintText: 'YYYY-MM-DD',
                          prefixIcon: Icons.calendar_today_outlined,
                        ),
                        onTap: () async {
                          final initial =
                              DateTime.tryParse(dobController.text.trim()) ??
                              DateTime(1990);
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
                    const SizedBox(width: 10),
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
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  style: fieldStyle,
                  initialValue:
                      ['Male', 'Female', 'Others'].contains(selectedGender)
                      ? selectedGender
                      : null,
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Gender *',
                    prefixIcon: Icons.wc_rounded,
                  ),
                  items: ['Male', 'Female', 'Others']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (value) {
                    setModalState(() => selectedGender = value);
                  },
                ),
                const HospitalFormSectionHeader(
                  title: 'Clinical Practice & Fees',
                  icon: Icons.local_hospital_outlined,
                  topPadding: 18,
                ),
                Obx(() {
                  final depts = doctorCtrl.departments;
                  if (depts.isEmpty) return const SizedBox.shrink();
                  final deptIds = depts
                      .map((d) => d['id']?.toString() ?? '')
                      .where((s) => s.isNotEmpty)
                      .toList();
                  final effectiveDeptId = deptIds.contains(selectedDepartmentId)
                      ? selectedDepartmentId
                      : deptIds.first;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<String>(
                      style: fieldStyle,
                      isExpanded: true,
                      initialValue: effectiveDeptId,
                      decoration: hospitalFormDecoration(
                        ctx,
                        labelText: 'Department *',
                        prefixIcon: Icons.apartment_outlined,
                      ),
                      items: depts
                          .map(
                            (d) => DropdownMenuItem<String>(
                              value: d['id'].toString(),
                              child: Text(
                                (d['title'] ?? d['name'] ?? 'Department')
                                    .toString(),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setModalState(() => selectedDepartmentId = value);
                        }
                      },
                    ),
                  );
                }),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qualificationController,
                        style: fieldStyle,
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'Qualification *',
                          hintText: 'BDS / MDS',
                          prefixIcon: Icons.school_outlined,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: specialistController,
                        style: fieldStyle,
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'Specialist *',
                          hintText: 'Endodontics',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: consultationFeeController,
                  style: fieldStyle,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'General Consultation Fee (₹) *',
                    hintText: 'e.g. 500',
                    prefixIcon: Icons.payments_outlined,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 14,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Used for general consultation bookings. Treatment plan charges are billed separately.',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const HospitalFormSectionHeader(
                  title: 'Identity & Background',
                  icon: Icons.badge_outlined,
                  topPadding: 18,
                ),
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
                    hintText: 'Enter 12-digit Aadhaar Number',
                    prefixIcon: Icons.credit_card_outlined,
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
                    labelText: 'Address *',
                    hintText: 'Clinic / residential address',
                    prefixIcon: Icons.location_on_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: practicingController,
                        style: fieldStyle,
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'Currently Practicing',
                          hintText: 'Practice / hospital',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: experienceController,
                        style: fieldStyle,
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'Experience (Yrs)',
                          hintText: 'e.g. 8',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: awardsController,
                  style: fieldStyle,
                  maxLines: 2,
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Awards & Achievements',
                    hintText: 'Optional recognitions or certifications',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: journeyController,
                  style: fieldStyle,
                  maxLines: 2,
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Experience Journey',
                    hintText: 'Brief clinical career summary',
                  ),
                ),
                if (needsPassword) ...[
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
                      hintText: 'Min 6-16 chars, 1 upper, 1 number, 1 symbol',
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
                      hintText: 'Re-enter password',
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
