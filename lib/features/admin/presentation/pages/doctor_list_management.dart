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
    _doctorController.loadDepartments();
    _filterDoctors(_searchController.text);
    _doctorController.getDoctorListData().then((_) {
      if (mounted) _filterDoctors(_searchController.text);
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
        final searchLower = query.toLowerCase();
        return name.contains(searchLower) || phone.contains(searchLower);
      }).toList();
    }
  }

  void _showFilterOptions(String filterType) {
    final values = _doctorController.adminDoctorList
        .map((d) => (d as Map)[filterType])
        .where((v) => v != null && v.toString().isNotEmpty)
        .toSet()
        .toList();

    showMenu(
      context: context,
      position: const RelativeRect.fromLTRB(100, 100, 0, 0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 8,
      color: Theme.of(context).colorScheme.surface,
      items: values
          .map(
            (value) => PopupMenuItem(
              value: value,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary
                        .withValues(alpha: 0.7),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      value.toString(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    ).then((selectedValue) {
      if (selectedValue != null) {
        setState(() {
          _selectedFilter = filterType;
          _selectedFilterValue = selectedValue.toString();
        });
        _filterDoctors(_searchController.text);
      }
    });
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
        title: Text(_screenTitle),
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
          //   onPressed: () async {
          //     HapticUtils.light();
          //     await _doctorController.getDoctorListData();
          //     _filterDoctors(_searchController.text);
          //   },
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: HospitalSearchField(
                    controller: _searchController,
                    hintText: 'Search by doctor name or mobile...',
                    onChanged: _filterDoctors,
                  ),
                ),
                const SizedBox(width: 12),
                PopupMenuButton(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 8,
                  offset: const Offset(0, 50),
                  icon: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(
                        Icons.tune,
                        color: Theme.of(context).colorScheme.primary,
                      ),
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
                            Icons.school,
                            size: 20,
                            color: Theme.of(context).colorScheme.primary,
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
                            Icons.medical_services,
                            size: 20,
                            color: Theme.of(context).colorScheme.primary,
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
                            Icons.business,
                            size: 20,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          const Text('Department'),
                        ],
                      ),
                    ),
                    if (_selectedFilter != null)
                      // const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'clear',
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.clear, size: 20, color: Colors.red[400]),
                            const SizedBox(width: 12),
                            Text(
                              'Clear Filter',
                              style: TextStyle(color: Colors.red[400]),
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
                // const SizedBox(width: 8),
                // DecoratedBox(
                //   decoration: BoxDecoration(
                //     color: Theme.of(context).colorScheme.primary,
                //     borderRadius: BorderRadius.circular(12),
                //   ),
                //   child: IconButton(
                //     onPressed: _showAddCategoryDialog,
                //     icon: const Icon(Icons.add, color: Colors.white),
                //   ),
                // ),
              ],
            ),
          ),
          if (_showDepartmentBar || _selectedDepartment != 'All')
            Obx(() {
              final apiDepts = _doctorController.departments
                  .map(
                    (d) =>
                        (d['title'] ?? d['department_name'] ?? d['name'] ?? '')
                            .toString()
                            .trim(),
                  )
                  .where((s) => s.isNotEmpty);
              final doctorDepts = _doctorController.adminDoctorList
                  .map(
                    (d) =>
                        ((d as Map)['department_name'] ?? '').toString().trim(),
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
                          .where((d) => (d as Map)['status'] == _statusFilter)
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 4,
                  ),
                  itemCount: deptOptions.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final dept = deptOptions[idx];
                    final selected = _selectedDepartment == dept;
                    return ChoiceChip(
                      label: Text('$dept (${countFor(dept)})'),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _selectedDepartment = dept);
                        _filterDoctors(_searchController.text);
                      },
                    );
                  },
                ),
              );
            }),
          Expanded(
            child: Obx(
              () => _filteredDoctors.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.people_outline,
                            size: 48,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No Doctors found',
                            style: TextStyle(color: Colors.grey[500]),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 8,
                      ),
                      itemCount: _filteredDoctors.length,
                      itemBuilder: (context, index) {
                        final doctor = _filteredDoctors[index];
                        final doctorName =
                            (doctor['name'] ??
                                    '${doctor['first_name'] ?? ''} ${doctor['surname'] ?? ''}')
                                .toString()
                                .trim();
                        final phone = doctor['phone'] ?? '';
                        final department = doctor['department_name'] ?? '';
                        final specialist = doctor['specialist'] ?? '';
                        final qualification = doctor['qualification'] ?? '';
                        final employeeNumber =
                            doctor['employee_number'] ?? 'N/A';
                        final status = doctor['status'] == 1
                            ? 'Active'
                            : 'Inactive';

                        final colors = [
                          Colors.blue,
                          Colors.green,
                          Colors.orange,
                          Colors.purple,
                        ];
                        final categoryColor = colors[index % colors.length];

                        final cleanForInitial = doctorName
                            .replaceFirst(
                              RegExp(r'^dr\.?\s*', caseSensitive: false),
                              '',
                            )
                            .trim();
                        final initial = cleanForInitial.isNotEmpty
                            ? cleanForInitial[0].toUpperCase()
                            : 'D';

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Material(
                            color: cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: borderColor),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                HapticUtils.light();
                                _openDoctorDetail(
                                  context,
                                  Map<String, dynamic>.from(doctor as Map),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 48,
                                          height: 48,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            color: categoryColor.withValues(
                                              alpha: 0.14,
                                            ),
                                          ),
                                          child: Text(
                                            initial,
                                            style: TextStyle(
                                              color: categoryColor,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 18,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                doctorName,
                                                style: theme
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.phone_outlined,
                                                    size: 14,
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Flexible(
                                                    child: Text(
                                                      phone,
                                                      style: theme
                                                          .textTheme
                                                          .bodySmall
                                                          ?.copyWith(
                                                            color: scheme
                                                                .onSurfaceVariant,
                                                          ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            if (doctor['bookable'] == false)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 4,
                                                ),
                                                child: Text(
                                                  'Locked: ${doctor['lock_reason'] ?? 'Expired Credential'}',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .error,
                                                  ),
                                                ),
                                              )
                                              else if ((int.tryParse(
                                                        '${doctor['expiring_credentials_count'] ?? 0}',
                                                      ) ??
                                                      0) >
                                                  0)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 4,
                                                      ),
                                                  child: Text(
                                                    '${doctor['expiring_credentials_count']} Credential Expiring Soon',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: isDark
                                                          ? const Color(
                                                              0xFFFBBF24,
                                                            )
                                                          : const Color(
                                                              0xFFB45309,
                                                            ),
                                                    ),
                                                  ),
                                                )
                                            else
                                              const SizedBox(height: 4),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                                  .withValues(alpha: 0.09),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              employeeNumber,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 10,
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .primary,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                                  .withValues(alpha: 0.09),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              status,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 10,
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .primary,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withValues(alpha: 0.09),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      department,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w400,
                                            fontSize: 10,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Theme.of(context).colorScheme.primary
                                              .withValues(alpha: 0.08),
                                          Theme.of(context).colorScheme.primary
                                              .withValues(alpha: 0.03),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: 0.2),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary
                                                    .withValues(alpha: 0.3),
                                                blurRadius: 6,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: const Icon(
                                            Icons.grade_outlined,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Wrap(
                                            spacing: 16,
                                            runSpacing: 6,
                                            children: [
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Qualification :',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color:
                                                              Theme.of(context)
                                                                  .colorScheme
                                                                  .onSecondary,
                                                          fontSize: 11,
                                                        ),
                                                  ),
                                                  Text(
                                                    qualification.toString(),
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodyMedium
                                                        ?.copyWith(
                                                          color: Theme.of(
                                                            context,
                                                          ).colorScheme.primary,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Specialist :',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color:
                                                              Theme.of(context)
                                                                  .colorScheme
                                                                  .onSecondary,
                                                          fontSize: 11,
                                                        ),
                                                  ),
                                                  Text(
                                                    specialist.toString(),
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodyMedium
                                                        ?.copyWith(
                                                          color: Theme.of(
                                                            context,
                                                          ).colorScheme.primary,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    spacing: 5,
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: () => _openDoctorDetail(
                                            context,
                                            Map<String, dynamic>.from(
                                              doctor as Map,
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.visibility_outlined,
                                            size: 16,
                                          ),
                                          label: const Text(
                                            'View',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 12,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                Theme.of(context)
                                                    .colorScheme
                                                    .secondary,
                                                Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                              ],
                                              begin: Alignment.bottomLeft,
                                              end: Alignment.topRight,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.blue.withValues(
                                                  alpha: 0.3,
                                                ),
                                                blurRadius: 6,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: ElevatedButton.icon(
                                            onPressed: () {
                                              AddDoctorHelper.addDoctorSheet(
                                                context,
                                                doctorData: doctor,
                                              );
                                            },
                                            icon: const Icon(
                                              Icons.edit,
                                              size: 16,
                                              color: Colors.white,
                                            ),
                                            label: const Text(
                                              'Edit',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  Colors.transparent,
                                              shadowColor: Colors.transparent,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 12,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      // Expanded(
                                      //   child: Container(
                                      //     decoration: BoxDecoration(
                                      //       gradient: LinearGradient(
                                      //         colors: [
                                      //           Theme.of(context)
                                      //               .colorScheme
                                      //               .error
                                      //               .withValues(alpha: 0.4),
                                      //           Theme.of(context)
                                      //               .colorScheme
                                      //               .error
                                      //               .withValues(alpha: 0.9),
                                      //         ],
                                      //         begin: Alignment.topLeft,
                                      //         end: Alignment.bottomRight,
                                      //       ),
                                      //       borderRadius: BorderRadius.circular(10),
                                      //       boxShadow: [
                                      //         BoxShadow(
                                      //           color: Colors.red.withValues(alpha: 0.3),
                                      //           blurRadius: 6,
                                      //           offset: const Offset(0, 2),
                                      //         ),
                                      //       ],
                                      //     ),
                                      //     child: ElevatedButton.icon(
                                      //       onPressed: () {},
                                      //       icon: const Icon(Icons.delete,
                                      //           size: 16, color: Colors.white),
                                      //       label: const Text('Delete',
                                      //           style: TextStyle(
                                      //               color: Colors.white,
                                      //               fontWeight: FontWeight.w600)),
                                      //       style: ElevatedButton.styleFrom(
                                      //         backgroundColor: Colors.transparent,
                                      //         shadowColor: Colors.transparent,
                                      //         padding: const EdgeInsets.symmetric(
                                      //             vertical: 12),
                                      //         shape: RoundedRectangleBorder(
                                      //           borderRadius: BorderRadius.circular(10),
                                      //         ),
                                      //       ),
                                      //     ),
                                      //   ),
                                      // ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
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
    var submitting = false;

    final hostTheme = Theme.of(context);
    final hostPureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        hostTheme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final sheetColor = hostPureDark
        ? AppTheme.pureDarkSurfaceColor
        : hostTheme.colorScheme.surface;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: BoxDecoration(
              color: sheetColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
              border: hostPureDark
                  ? const Border(
                      top: BorderSide(color: AppTheme.pureDarkBorderColor),
                    )
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: Icon(
                            Icons.arrow_back,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        doctorData != null ? 'Edit Doctor' : 'Add Doctor',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _buildFormField(
                            context,
                            'First Name',
                            isRequired: true,
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: firstNameController,
                              decoration: _getInputDecoration(context),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Last Name',
                            isRequired: true,
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: surnameController,
                              decoration: _getInputDecoration(context),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Mobile Number',
                            isRequired: true,
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: phoneController,
                              keyboardType: TextInputType.phone,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(10),
                              ],
                              maxLength: 10,
                              decoration: _getInputDecoration(
                                context,
                                'Enter 10-digit mobile number',
                                Icons.phone,
                              ),
                            ),
                          ),
                          Obx(() {
                            final depts = doctorCtrl.departments;
                            if (depts.isEmpty) return const SizedBox.shrink();
                            final deptIds = depts
                                .map((d) => d['id']?.toString() ?? '')
                                .where((s) => s.isNotEmpty)
                                .toList();
                            final effectiveDeptId =
                                deptIds.contains(selectedDepartmentId)
                                ? selectedDepartmentId
                                : deptIds.first;
                            return _buildFormField(
                              context,
                              'Department',
                              isRequired: true,
                              child: DropdownButtonFormField<String>(
                                style: Theme.of(context).textTheme.displayMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                    ),
                                initialValue: effectiveDeptId,
                                decoration: _getInputDecoration(context),
                                items: depts
                                    .map(
                                      (d) => DropdownMenuItem<String>(
                                        value: d['id'].toString(),
                                        child: Text(
                                          (d['title'] ??
                                                  d['name'] ??
                                                  'Department')
                                              .toString(),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) {
                                  if (value != null) {
                                    setModalState(
                                      () => selectedDepartmentId = value,
                                    );
                                  }
                                },
                              ),
                            );
                          }),
                          _buildFormField(
                            context,
                            'General consultation fee (₹)',
                            isRequired: true,
                            child: TextField(
                              controller: consultationFeeController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              decoration: _getInputDecoration(
                                context,
                                'Enter consultation charge',
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              'Used for general consultation bookings. Treatment plan charges are billed separately.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Qualification',
                            isRequired: true,
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: qualificationController,
                              decoration: _getInputDecoration(
                                context,
                                'Enter qualification',
                              ),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Specialist',
                            isRequired: true,
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: specialistController,
                              decoration: _getInputDecoration(
                                context,
                                'Enter specialist area',
                              ),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Email',
                            isRequired: true,
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: emailController,
                              decoration: _getInputDecoration(
                                context,
                                'Enter email',
                                Icons.email,
                              ),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Date of Birth',
                            isRequired: true,
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: dobController,
                              decoration: _getInputDecoration(
                                context,
                                'YYYY-MM-DD',
                                Icons.calendar_today,
                              ),
                              readOnly: true,
                              onTap: () async {
                                final initial =
                                    DateTime.tryParse(
                                      dobController.text.trim(),
                                    ) ??
                                    DateTime(1990);
                                final now = DateTime.now();
                                final pickedDate = await showDatePicker(
                                  context: context,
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
                                  context,
                                  isRequired: true,
                                  'Age',
                                  child: TextField(
                                    style: Theme.of(context)
                                        .textTheme
                                        .displayMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                        ),
                                    controller: ageController,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(3),
                                    ],
                                    decoration: _getInputDecoration(context),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildFormField(
                                  context,
                                  'Gender',
                                  isRequired: true,
                                  child: DropdownButtonFormField<String>(
                                    style: Theme.of(context)
                                        .textTheme
                                        .displayMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                        ),
                                    initialValue:
                                        [
                                          'Male',
                                          'Female',
                                          'Others',
                                        ].contains(selectedGender)
                                        ? selectedGender
                                        : null,
                                    decoration: _getInputDecoration(context),
                                    items: ['Male', 'Female', 'Others']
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
                            context,
                            'Aadhar Number',
                            isRequired: true,
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: aadharController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(12),
                              ],
                              maxLength: 12,
                              decoration: _getInputDecoration(
                                context,
                                'Enter 12-digit Aadhaar Number',
                              ),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Address',
                            isRequired: true,
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: addressController,
                              decoration: _getInputDecoration(
                                context,
                                'Enter Address',
                              ),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Currently Practicing',
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: practicingController,
                              decoration: _getInputDecoration(
                                context,
                                'Enter current practice',
                              ),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Experience (Years)',
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: experienceController,
                              decoration: _getInputDecoration(
                                context,
                                'Enter years of experience',
                              ),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Awards & Achievements',
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: awardsController,
                              maxLines: 2,
                              decoration: _getInputDecoration(
                                context,
                                'Enter awards and achievements',
                              ),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Experience Journey',
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: journeyController,
                              maxLines: 2,
                              decoration: _getInputDecoration(
                                context,
                                'Describe your professional journey and experience',
                              ),
                            ),
                          ),
                          if (doctorData == null || doctorData.isEmpty)
                            _buildFormField(
                              context,
                              'Password',
                              isRequired: true,
                              child: TextField(
                                controller: passwordController,
                                obscureText: true,
                                style: Theme.of(context).textTheme.displayMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                    ),
                                decoration: _getInputDecoration(
                                  context,
                                  'Min 6-16 chars, 1 upper, 1 number, 1 symbol',
                                ),
                              ),
                            ),
                          if (doctorData == null || doctorData.isEmpty)
                            _buildFormField(
                              context,
                              'Confirm Password',
                              isRequired: true,
                              child: TextField(
                                controller: confirmPasswordController,
                                obscureText: true,
                                style: Theme.of(context).textTheme.displayMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                    ),
                                decoration: _getInputDecoration(
                                  context,
                                  'Confirm password',
                                ),
                              ),
                            ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => Navigator.pop(context),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(50),
                                    ),
                                  ),
                                  child: const Text(
                                    'Cancel',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DecoratedBox(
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
                                  child: ElevatedButton(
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
                                                'Validation Error',
                                                phoneErr,
                                                snackPosition:
                                                    SnackPosition.BOTTOM,
                                              );
                                              return;
                                            }
                                            final consultationFee =
                                                int.tryParse(
                                                  consultationFeeController.text
                                                      .trim(),
                                                ) ??
                                                0;
                                            if (consultationFee < 1) {
                                              Get.snackbar(
                                                'Validation Error',
                                                'Enter a consultation fee greater than zero.',
                                                snackPosition:
                                                    SnackPosition.BOTTOM,
                                              );
                                              return;
                                            }
                                            final aadharErr =
                                                AppConstants.validateFixedDigits(
                                                  aadharController.text,
                                                  length: 12,
                                                  label: 'Aadhaar number',
                                                );
                                            if (aadharErr != null) {
                                              Get.snackbar(
                                                'Validation Error',
                                                aadharErr,
                                                snackPosition:
                                                    SnackPosition.BOTTOM,
                                              );
                                              return;
                                            }
                                            if (doctorData == null) {
                                              final pwErr =
                                                  AppConstants.validateStrongPassword(
                                                    passwordController.text,
                                                  );
                                              if (pwErr != null) {
                                                Get.snackbar(
                                                  'Password Error',
                                                  pwErr,
                                                  snackPosition:
                                                      SnackPosition.BOTTOM,
                                                );
                                                return;
                                              }
                                            }

                                            setModalState(
                                              () => submitting = true,
                                            );
                                            final fullName =
                                                '${firstNameController.text.trim()} ${surnameController.text.trim()}'
                                                    .trim();
                                            final deptId =
                                                doctorCtrl
                                                    .departments
                                                    .isNotEmpty
                                                ? (doctorCtrl.departments.any(
                                                        (d) =>
                                                            d['id']
                                                                ?.toString() ==
                                                            selectedDepartmentId,
                                                      )
                                                      ? selectedDepartmentId
                                                      : doctorCtrl
                                                            .departments
                                                            .first['id']
                                                            .toString())
                                                : selectedDepartmentId;
                                            if (doctorData != null) {
                                              final updatedData = {
                                                'id': doctorData['id'],
                                                'name': fullName,
                                                'first_name':
                                                    firstNameController.text
                                                        .trim(),
                                                'surname': surnameController
                                                    .text
                                                    .trim(),
                                                'department_id': deptId,
                                                'consultation_fee':
                                                    consultationFee,
                                                'phone': phoneController.text
                                                    .trim(),
                                                'qualification':
                                                    qualificationController.text
                                                        .trim(),
                                                'specialist':
                                                    specialistController.text
                                                        .trim(),
                                                'email': emailController.text
                                                    .trim(),
                                                'dob': dobController.text
                                                    .trim(),
                                                'age':
                                                    int.tryParse(
                                                      ageController.text.trim(),
                                                    ) ??
                                                    ageController.text.trim(),
                                                'gender': selectedGender,
                                                'aadhar_number':
                                                    aadharController.text
                                                        .trim(),
                                                'address': addressController
                                                    .text
                                                    .trim(),
                                                'currently_practicing':
                                                    practicingController.text
                                                        .trim(),
                                                'experience':
                                                    experienceController.text
                                                        .trim(),
                                                'awards_achievements':
                                                    awardsController.text
                                                        .trim(),
                                                'journey': journeyController
                                                    .text
                                                    .trim(),
                                              };

                                              final ok = await doctorCtrl
                                                  .updateDoctorData(
                                                    updatedData,
                                                  );
                                              if (ok && context.mounted) {
                                                Navigator.pop(context);
                                              } else if (context.mounted) {
                                                setModalState(
                                                  () => submitting = false,
                                                );
                                              }
                                            } else {
                                              final addData = {
                                                'name': fullName,
                                                'first_name':
                                                    firstNameController.text
                                                        .trim(),
                                                'surname': surnameController
                                                    .text
                                                    .trim(),
                                                'phone': phoneController.text
                                                    .trim(),
                                                'qualification':
                                                    qualificationController.text
                                                        .trim(),
                                                'specialist':
                                                    specialistController.text
                                                        .trim(),
                                                'department_id': deptId,
                                                'consultation_fee':
                                                    consultationFee,
                                                'email': emailController.text
                                                    .trim(),
                                                'dob': dobController.text
                                                    .trim(),
                                                'age':
                                                    int.tryParse(
                                                      ageController.text.trim(),
                                                    ) ??
                                                    ageController.text.trim(),
                                                'gender': selectedGender,
                                                'aadhar_number':
                                                    aadharController.text
                                                        .trim(),
                                                'address': addressController
                                                    .text
                                                    .trim(),
                                                'currently_practicing':
                                                    practicingController.text
                                                        .trim(),
                                                'experience':
                                                    experienceController.text
                                                        .trim(),
                                                'awards_achievements':
                                                    awardsController.text
                                                        .trim(),
                                                'journey': journeyController
                                                    .text
                                                    .trim(),
                                                'password':
                                                    passwordController.text,
                                                'confirm_password':
                                                    confirmPasswordController
                                                        .text,
                                              };
                                              final ok = await doctorCtrl
                                                  .addDoctorData(addData);
                                              if (ok && context.mounted) {
                                                Navigator.pop(context);
                                              } else if (context.mounted) {
                                                setModalState(
                                                  () => submitting = false,
                                                );
                                              }
                                            }
                                          },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: submitting
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : (doctorData != null
                                              ? const Text('Update')
                                              : const Text('Submit')),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _buildFormField(
    BuildContext context,
    String title, {
    required Widget child,
    bool isRequired = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: RichText(
              text: TextSpan(
                text: title,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontWeight: FontWeight.w600),
                children: [
                  if (isRequired)
                    TextSpan(
                      text: ' *',
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  static InputDecoration _getInputDecoration(
    BuildContext context, [
    String? label,
    IconData? icon,
  ]) {
    final scheme = Theme.of(context).colorScheme;
    final pureDark =
        Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
    final fieldBorder = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    return InputDecoration(
      hintText: label,
      hintStyle: label != null
          ? TextStyle(
              color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            )
          : null,
      prefixIcon: icon != null
          ? Icon(icon, color: scheme.onSurfaceVariant)
          : null,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: fieldBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: fieldBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
      filled: true,
      fillColor: pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }
}
