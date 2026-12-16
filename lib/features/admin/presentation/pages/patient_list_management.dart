import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_patient_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_patient_detail_screen.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';

class PatientlistManagement extends StatefulWidget {
  const PatientlistManagement({super.key});

  @override
  State<PatientlistManagement> createState() => _PatientlistManagementState();
}

class _PatientlistManagementState extends State<PatientlistManagement> {
  final AdminPatientController _patientController = Get.put(
    AdminPatientController(),
  );
  final TextEditingController _searchController = TextEditingController();
  final RxList<dynamic> _filteredPatients = <dynamic>[].obs;
  String? _selectedFilter;
  String? _selectedFilterValue;
  late final Worker _patientListWorker;
  Worker? _hospitalSwitchWorker;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map && args['genderFilter'] != null) {
      final rawGender = args['genderFilter'].toString().trim();
      if (rawGender.isNotEmpty) {
        _selectedFilter = 'gender';
        _selectedFilterValue = rawGender;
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

  void _openPatientDetail(BuildContext context, Map<String, dynamic> patient) {
    Get.to(() => AdminPatientDetailScreen(patient: patient));
  }

  void _filterPatients(String query) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Patient List'),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () async {
              await _patientController.getPatientListData();
              _filterPatients(_searchController.text);
            },
          ),
          IconButton(
            icon: const Icon(Icons.person_add_rounded),
            onPressed: () => AddPatientHelper.addPatientSheet(context),
          ),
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
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: _filterPatients,
                      decoration: InputDecoration(
                        hintText: 'Search by patient name,mobile...',
                        hintStyle: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.surface,
                        prefixIcon: Icon(Icons.search, color: Colors.grey[400]),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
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
                      value: 'gender',
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.person,
                            size: 20,
                            color: Theme.of(context).colorScheme.primary,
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
                            Icons.category,
                            size: 20,
                            color: Theme.of(context).colorScheme.primary,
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
                      _filterPatients(_searchController.text);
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
          Expanded(
            child: Obx(
              () => _filteredPatients.isEmpty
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
                            'No Patients found',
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
                      itemCount: _filteredPatients.length,
                      itemBuilder: (context, index) {
                        final patient = _filteredPatients[index];
                        final patientId = patient['id'] ?? '';
                        final patientName =
                            (patient['name'] ??
                                    '${patient['first_name'] ?? ''} ${patient['surname'] ?? ''}')
                                .toString()
                                .trim();
                        final phone = (patient['phone'] ?? '').toString();
                        final globalId =
                            patient['global_patient_id']?.toString() ?? '';
                        final regNo = globalId.isNotEmpty
                            ? '$globalId (${patient['patient_reg_no'] ?? 'N/A'})'
                            : (patient['patient_reg_no'] ?? 'N/A').toString();
                        final age = patient['age'] ?? 'N/A';
                        final gender = patient['gender'] ?? '';
                        final status = patient['status'] == 1
                            ? 'Active'
                            : 'Inactive';
                        final createdAt = patient['created_at'] ?? '';

                        final colors = [
                          Colors.blue,
                          Colors.green,
                          Colors.orange,
                          Colors.purple,
                        ];
                        final categoryColor = colors[index % colors.length];

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _openPatientDetail(
                              context,
                              Map<String, dynamic>.from(patient as Map),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: categoryColor.withValues(
                                            alpha: 0.1,
                                          ),
                                        ),
                                        child: Text(
                                          patientName.isNotEmpty
                                              ? patientName[0].toUpperCase()
                                              : 'P',
                                          style: TextStyle(
                                            color: categoryColor,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 17,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              patientName.isNotEmpty
                                                  ? patientName
                                                  : 'Patient',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.phone,
                                                  size: 14,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                                const SizedBox(width: 4),
                                                Flexible(
                                                  child: Text(
                                                    phone.isNotEmpty
                                                        ? phone
                                                        : 'No phone',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodyMedium
                                                        ?.copyWith(
                                                          color: Theme.of(context)
                                                              .colorScheme
                                                              .onSurfaceVariant,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 120,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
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
                                                'Age: $age • $gender',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 10,
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .primary,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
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
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 10,
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .primary,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.all(12),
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
                                          ),
                                          child: const Icon(
                                            Icons.schedule_outlined,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Registered:',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                      fontSize: 11,
                                                    ),
                                              ),
                                              Text(
                                                createdAt.isNotEmpty
                                                    ? createdAt.split(' ')[0]
                                                    : 'N/A',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .primary,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              regNo,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 11,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Column(
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: () =>
                                                  _openPatientDetail(
                                                    context,
                                                    Map<String, dynamic>.from(
                                                      patient as Map,
                                                    ),
                                                  ),
                                              icon: const Icon(
                                                Icons.visibility_outlined,
                                                size: 16,
                                              ),
                                              label: const FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  'View',
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              style: OutlinedButton.styleFrom(
                                                minimumSize: const Size(0, 40),
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 8,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: FilledButton.icon(
                                              onPressed: () {
                                                AddPatientHelper.addPatientSheet(
                                                  context,
                                                  patientData: patient,
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                                size: 16,
                                              ),
                                              label: const FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  'Edit',
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              style: FilledButton.styleFrom(
                                                minimumSize: const Size(0, 40),
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 8,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: () async {
                                                final targetId =
                                                    (globalId.isNotEmpty
                                                            ? globalId
                                                            : patientId
                                                                  .toString())
                                                        .trim();
                                                if (targetId.isEmpty) return;
                                                await Get.dialog(
                                                  const Center(
                                                    child:
                                                        CircularProgressIndicator(),
                                                  ),
                                                  barrierDismissible: false,
                                                );
                                                try {
                                                  final summary =
                                                      await _patientController
                                                          .generateAiSummary(
                                                            targetId,
                                                          );
                                                  if (Get.isDialogOpen ??
                                                      false) {
                                                    Get.back();
                                                  }
                                                  if (context.mounted) {
                                                    await showDialog<void>(
                                                      context: context,
                                                      builder: (ctx) => AlertDialog(
                                                        title: Text(
                                                          'AI Summary: $patientName',
                                                        ),
                                                        content: SingleChildScrollView(
                                                          child:
                                                              summary.isNotEmpty
                                                              ? HospitalFormattedSummary(
                                                                  rawSummary:
                                                                      summary,
                                                                )
                                                              : const Text(
                                                                  'No summary returned.',
                                                                ),
                                                        ),
                                                        actions: [
                                                          TextButton(
                                                            onPressed: () =>
                                                                Navigator.pop(
                                                                  ctx,
                                                                ),
                                                            child: const Text(
                                                              'Close',
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                  }
                                                } catch (e) {
                                                  if (Get.isDialogOpen ??
                                                      false) {
                                                    Get.back();
                                                  }
                                                  Get.snackbar(
                                                    'AI Summary',
                                                    e.toString().replaceFirst(
                                                      'Exception: ',
                                                      '',
                                                    ),
                                                    snackPosition:
                                                        SnackPosition.BOTTOM,
                                                  );
                                                }
                                              },
                                              icon: const Icon(
                                                Icons.auto_awesome,
                                                size: 16,
                                              ),
                                              label: const FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  'AI Summary',
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              style: OutlinedButton.styleFrom(
                                                minimumSize: const Size(0, 40),
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 8,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: () {
                                                _patientController
                                                    .deletePatientData(
                                                      patient['id'].toString(),
                                                    );
                                              },
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                size: 16,
                                              ),
                                              label: const FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  'Delete',
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: Theme.of(
                                                  context,
                                                ).colorScheme.error,
                                                side: BorderSide(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .error
                                                      .withValues(alpha: 0.5),
                                                ),
                                                minimumSize: const Size(0, 40),
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 8,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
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
