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

  void _showFilterOptions(String filterType) {
    final values = _patientController.adminPatientList
        .map((p) => (p as Map)[filterType])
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
        _filterPatients(_searchController.text);
      }
    });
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
        title: Text(_customTitle ?? 'Patient List'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: (pureDark
                    ? AppTheme.pureDarkBorderColor
                    : scheme.outlineVariant)
                .withValues(alpha: 0.65),
          ),
        ),
        actions: [
          AppBarActionButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
          const SizedBox(width: 8),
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
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                4,
                                16,
                                24,
                              ),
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
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: categoryColor.withValues(
                          alpha: isDark ? 0.18 : 0.12,
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: categoryColor.withValues(alpha: 0.28),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        patientName.isNotEmpty
                            ? patientName[0].toUpperCase()
                            : 'P',
                        style: TextStyle(
                          color: isDark
                              ? Color.lerp(categoryColor, Colors.white, 0.25)
                              : categoryColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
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
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openPatientDetail(context, patient),
                        icon: const Icon(Icons.visibility_outlined, size: 14),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'View',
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
                                  title: Text('AI Summary: $patientName'),
                                  content: SingleChildScrollView(
                                    child: summary.isNotEmpty
                                        ? HospitalFormattedSummary(
                                            rawSummary: summary,
                                          )
                                        : const Text('No summary returned.'),
                                  ),
                                  actions: [
                                    TextButton(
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
  static Future<void> addPatientSheet(
    BuildContext context, {
    Map<String, dynamic>? patientData,
  }) {
    final firstNameController = TextEditingController(
      text: patientData?['first_name'],
    );
    final surnameController = TextEditingController(
      text: patientData?['surname'],
    );
    final phoneController = TextEditingController(text: patientData?['phone']);
    final emailController = TextEditingController(text: patientData?['email']);
    final dobController = TextEditingController(text: patientData?['dob']);
    final ageController = TextEditingController(
      text: patientData?['age']?.toString(),
    );
    final regNoController = TextEditingController(
      text: patientData?['patient_reg_no'],
    );
    final professionController = TextEditingController(
      text: patientData?['profession'],
    );
    final addressController = TextEditingController(
      text: patientData?['address'],
    );
    final contactNameController = TextEditingController(
      text: patientData?['primary_contact_name'],
    );
    final relationshipController = TextEditingController(
      text: patientData?['relationship'],
    );
    final contactMobileController = TextEditingController(
      text: patientData?['contact_mobile'],
    );
    String? selectedGender = patientData?['gender'];
    var submitting = false;
    return showModalBottomSheet<void>(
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
              color: Theme.of(context).colorScheme.surface,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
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
                        patientData != null ? 'Edit Patient' : 'Add Patient',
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
                                    DateTime(1995);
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
                            'Registration Number',
                            isRequired: true,
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: regNoController,
                              decoration: _getInputDecoration(
                                context,
                                'Auto Generated if empty',
                              ),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Email',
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
                            'Profession',
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: professionController,
                              decoration: _getInputDecoration(
                                context,
                                'Enter profession',
                                Icons.work,
                              ),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Emergency Contact Name',
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: contactNameController,
                              decoration: _getInputDecoration(context),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Relationship',
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: relationshipController,
                              decoration: _getInputDecoration(context),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Emergency Contact Mobile',
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: contactMobileController,
                              decoration: _getInputDecoration(context),
                            ),
                          ),
                          _buildFormField(
                            context,
                            'Address',
                            child: TextField(
                              style: Theme.of(context).textTheme.displayMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                              controller: addressController,
                              maxLines: 2,
                              decoration: _getInputDecoration(context),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSecondary
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(50),
                                  ),
                                  child: ElevatedButton(
                                    onPressed: () => Navigator.pop(context),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text(
                                      'Cancel',
                                      style: TextStyle(color: Colors.grey),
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
                                                'Validation',
                                                phoneErr,
                                                snackPosition:
                                                    SnackPosition.BOTTOM,
                                              );
                                              return;
                                            }
                                            setModalState(
                                              () => submitting = true,
                                            );
                                            final parsedAge = int.tryParse(
                                              ageController.text.trim(),
                                            );
                                            final updatedData =
                                                <String, dynamic>{
                                                  if (patientData != null)
                                                    'id': patientData['id'],
                                                  'first_name':
                                                      firstNameController.text
                                                          .trim(),
                                                  'surname': surnameController
                                                      .text
                                                      .trim(),
                                                  'phone': phoneController.text
                                                      .trim(),
                                                  'email': emailController.text
                                                      .trim(),
                                                  if (dobController.text
                                                      .trim()
                                                      .isNotEmpty)
                                                    'dob': dobController.text
                                                        .trim(),
                                                  if (parsedAge != null)
                                                    'age': parsedAge,
                                                  'gender': selectedGender,
                                                  'patient_reg_no':
                                                      regNoController.text
                                                          .trim(),
                                                  'profession':
                                                      professionController.text
                                                          .trim(),
                                                  'address': addressController
                                                      .text
                                                      .trim(),
                                                  'primary_contact_name':
                                                      contactNameController.text
                                                          .trim(),
                                                  'relationship':
                                                      relationshipController
                                                          .text
                                                          .trim(),
                                                  'contact_mobile':
                                                      contactMobileController
                                                          .text
                                                          .trim(),
                                                };
                                            final patientController =
                                                Get.find<
                                                  AdminPatientController
                                                >();

                                            final ok = patientData != null
                                                ? await patientController
                                                      .updatePatientData(
                                                        updatedData,
                                                      )
                                                : await patientController
                                                      .addPatientData(
                                                        updatedData,
                                                      );
                                            if (ok && context.mounted) {
                                              Navigator.pop(context);
                                            } else if (context.mounted) {
                                              setModalState(
                                                () => submitting = false,
                                              );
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
                                        : Text(
                                            patientData != null
                                                ? 'Update'
                                                : 'Submit',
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
    return InputDecoration(
      hintText: label,
      hintStyle: label != null
          ? TextStyle(
              color: Theme.of(context).colorScheme.onSecondary
                  .withValues(alpha: 0.5),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            )
          : null,
      prefixIcon: icon != null
          ? Icon(
              icon,
              color: Theme.of(context).colorScheme.onSecondary
                  .withValues(alpha: 0.7),
            )
          : null,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
      ),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
    );
  }
}
