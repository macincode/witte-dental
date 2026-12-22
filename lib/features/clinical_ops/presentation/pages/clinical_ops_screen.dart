import 'package:dio/dio.dart' show DioException, Options;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../phase2/presentation/widgets/lab_case_attachments_sheet.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class ClinicalOpsScreen extends StatefulWidget {
  const ClinicalOpsScreen({
    super.key,
    required this.module,
    this.embedded = false,
    this.onOpenDrawer,
  });

  /// Must be one of: 'lab_cases', 'sterilization_logs', 'audit_logs'
  final String module;
  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<ClinicalOpsScreen> createState() => _ClinicalOpsScreenState();
}

class _ClinicalOpsScreenState extends State<ClinicalOpsScreen> {
  static const List<String> _labCaseStages = [
    'Impression Taken',
    'Sent to Lab',
    'In Fabrication',
    'Try-In Received',
    'Quality Check',
    'Delivered to Patient',
  ];

  static const List<String> _labCaseTypes = [
    'Zirconia Crown',
    'PFM Crown',
    'E-max Veneer',
    'Dental Bridge',
    'Clear Aligner',
    'Complete Denture',
    'Cast Partial Denture',
    'Implant Abutment / Crown',
    'Night Guard / Splint',
    'Ortho Retainer',
  ];

  static const List<String> _labShades = [
    'A1',
    'A2',
    'A3',
    'A3.5',
    'A4',
    'B1',
    'B2',
    'B3',
    'C1',
    'C2',
    'D2',
    'BL2',
    'N/A',
  ];

  static const List<String> _cycleTypes = [
    'Class B Vacuum (134°C / 2.1 bar)',
    'Wrapped Instruments (134°C / 18 min)',
    'Gravity Cycle (121°C / 30 min)',
    'Flash / Unwrapped (134°C / 4 min)',
    'Cold Chemical Sterilization',
  ];

  static const List<String> _autoclaveUnits = [
    'Autoclave #1',
    'Autoclave #2',
    'Class B Vacuklav',
    'Ultrasonic Cleaner',
  ];

  static const List<String> _operatories = [
    'Operatory 1',
    'Operatory 2',
    'Operatory 3',
    'Sterilization Room',
  ];

  static const List<String> _indicatorOptions = ['Pass', 'Fail'];
  static const List<String> _sporeOptions = ['Pending', 'Pass', 'Fail'];

  static const List<Map<String, String>> _auditCategories = [
    {'id': 'all', 'label': 'All Categories'},
    {'id': 'patient', 'label': 'Patient Records'},
    {'id': 'clinical', 'label': 'Clinical / AI'},
    {'id': 'lab', 'label': 'Lab Cases'},
    {'id': 'sterilization', 'label': 'Sterilization'},
    {'id': 'data', 'label': 'Import / Export'},
    {'id': 'settings', 'label': 'Settings & Security'},
  ];

  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _records = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _staffMembers = [];
  String _searchQuery = '';
  String _auditCategory = 'all';

  String get _title {
    switch (widget.module) {
      case 'lab_cases':
        return 'Lab Cases';
      case 'sterilization_logs':
        return 'Sterilization Logs';
      case 'audit_logs':
        return 'Audit Logs';
      default:
        return 'Clinical Operations';
    }
  }

  IconData get _moduleIcon {
    switch (widget.module) {
      case 'lab_cases':
        return Icons.biotech_rounded;
      case 'sterilization_logs':
        return Icons.cleaning_services_rounded;
      default:
        return Icons.fact_check_rounded;
    }
  }

  bool get _canMutate {
    if (widget.module == 'audit_logs') return false;
    if (widget.module == 'lab_cases') {
      return _auth.hasAccess(
        [
          AppConstants.roleIdSuperAdmin,
          AppConstants.roleIdAdmin,
          AppConstants.roleIdDoctor,
          AppConstants.roleIdStaff,
        ],
        staffCategories: [
          AppConstants.staffCategoryAdmin,
          AppConstants.staffCategoryClinicalAssistant,
          AppConstants.staffCategoryLaboratory,
        ],
      );
    }
    if (widget.module == 'sterilization_logs') {
      return _auth.hasAccess(
        [
          AppConstants.roleIdSuperAdmin,
          AppConstants.roleIdAdmin,
          AppConstants.roleIdDoctor,
          AppConstants.roleIdStaff,
        ],
        staffCategories: [
          AppConstants.staffCategoryAdmin,
          AppConstants.staffCategoryClinicalAssistant,
          AppConstants.staffCategoryLaboratory,
          AppConstants.staffCategoryRadiology,
        ],
      );
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _loadRecords();
    if (widget.module != 'audit_logs') {
      _loadReferenceOptions();
    }
  }

  Future<void> _loadReferenceOptions() async {
    Future<List<Map<String, dynamic>>> fetchList(String endpoint) async {
      try {
        final res = await _api.get(endpoint);
        final body = res.data;
        final raw = (body is Map && body['data'] is List)
            ? body['data'] as List
            : (body is List ? body : const <dynamic>[]);
        return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
      } catch (_) {
        return const [];
      }
    }

    final results = await Future.wait([
      fetchList(ApiEndpoints.getPatientList),
      fetchList(ApiEndpoints.getDoctorList),
      if (!_auth.isPatient && !_auth.isDoctor)
        fetchList(ApiEndpoints.getStaffList)
      else
        Future.value(const <Map<String, dynamic>>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _patients = results[0];
      _doctors = results[1]
          .where((d) => d['status'] == null || '${d['status']}' == '1')
          .toList();
      _staffMembers = results[2];
    });
  }

  List<String> _mergeOptions(List<String> defaults, String? current) {
    final items = <String>[...defaults];
    final val = current?.trim() ?? '';
    if (val.isNotEmpty && val.toLowerCase() != 'null' && !items.contains(val)) {
      items.insert(0, val);
    }
    return items;
  }

  String _pickInitialValue(dynamic raw, String fallback) {
    final value = (raw ?? '').toString().trim();
    if (value.isNotEmpty && value.toLowerCase() != 'null') return value;
    return fallback;
  }

  String _resolvePersonName(Map<String, dynamic> p) {
    final direct = (p['name'] ?? '').toString().trim();
    if (direct.isNotEmpty) return direct;
    return '${p['first_name'] ?? ''} ${p['surname'] ?? p['sur_name'] ?? ''}'
        .trim();
  }

  Future<String?> _pickIsoDate(
    BuildContext ctx,
    String currentIso, {
    DateTime? firstDate,
    DateTime? lastDate,
  }) async {
    final initial = DateTime.tryParse(currentIso.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: ctx,
      initialDate: initial,
      firstDate: firstDate ?? DateTime(2020),
      lastDate: lastDate ?? DateTime(2035),
    );
    if (picked == null) return null;
    return DateFormat('yyyy-MM-dd').format(picked);
  }

  String _resolvePatientDisplayName(Map<String, dynamic> p) {
    final full =
        '${p['first_name'] ?? ''} ${p['surname'] ?? p['sur_name'] ?? ''}'
            .trim();
    if (full.isNotEmpty) return full;
    final direct = (p['name'] ?? p['patient_name'] ?? '').toString().trim();
    if (direct.isNotEmpty) return direct;
    return 'Patient';
  }

  String _resolvePatientRegNo(Map<String, dynamic> p) {
    return (p['patient_reg_no'] ??
            p['registration_number'] ??
            p['global_patient_id'] ??
            p['patient_unique_id'] ??
            p['reg_no'] ??
            p['patient_id'] ??
            p['employee_number'] ??
            '')
        .toString()
        .trim();
  }

  Future<Map<String, dynamic>?> _pickPatientDialog(
    BuildContext ctx,
    String currentName,
  ) async {
    var query = '';
    final manualCtrl = TextEditingController(text: currentName);
    return showDialog<Map<String, dynamic>>(
      context: ctx,
      builder: (dCtx) {
        return StatefulBuilder(
          builder: (dCtx, setDialogState) {
            final q = query.trim().toLowerCase();
            final filtered = q.isEmpty
                ? _patients
                : _patients.where((p) {
                    final name = _resolvePatientDisplayName(p).toLowerCase();
                    final reg = _resolvePatientRegNo(p).toLowerCase();
                    final phone =
                        (p['phone_no'] ??
                                p['phone'] ??
                                p['contact_mobile'] ??
                                p['mobile_no'] ??
                                '')
                            .toString()
                            .toLowerCase();
                    return name.contains(q) ||
                        reg.contains(q) ||
                        phone.contains(q);
                  }).toList();

            return AlertDialog(
              title: const Text('Select Patient'),
              content: SizedBox(
                width: double.maxFinite,
                height: 360,
                child: Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search_rounded),
                        hintText: 'Search name, reg no, or phone...',
                        isDense: true,
                      ),
                      onChanged: (v) => setDialogState(() => query = v),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('No matching registered patient.'),
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: manualCtrl,
                                    decoration: const InputDecoration(
                                      labelText:
                                          'Or type patient name manually',
                                      isDense: true,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, idx) {
                                final p = filtered[idx];
                                final name = _resolvePatientDisplayName(p);
                                final reg = _resolvePatientRegNo(p);
                                final phone =
                                    (p['phone_no'] ??
                                            p['phone'] ??
                                            p['contact_mobile'] ??
                                            p['mobile_no'] ??
                                            '')
                                        .toString()
                                        .trim();
                                return ListTile(
                                  dense: true,
                                  title: Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    [
                                      reg,
                                      phone,
                                    ].where((s) => s.isNotEmpty).join(' • '),
                                  ),
                                  onTap: () => Navigator.of(dCtx).pop({
                                    'patientId': (p['id'] ?? '').toString(),
                                    'patientName': name,
                                    'patientRegNo': reg,
                                    'globalPatientId':
                                        (p['global_patient_id'] ?? '')
                                            .toString(),
                                    'patientPhone': phone,
                                  }),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dCtx).pop(),
                  child: const Text('Cancel'),
                ),
                if (filtered.isEmpty)
                  FilledButton(
                    onPressed: () {
                      final name = manualCtrl.text.trim();
                      if (name.isEmpty) return;
                      Navigator.of(dCtx).pop({'patientName': name});
                    },
                    child: const Text('Use Name'),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _loadRecords() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await _api.get(
        '${ApiEndpoints.clinicalOpsBase}/${widget.module}',
      );
      final body = response.data;
      if (response.statusCode == 403) {
        setState(() {
          _error = ApiServices.extractErrorMessage(
            body,
            fallback: 'You are not authorized to view $_title.',
          );
        });
        return;
      }

      var raw = <dynamic>[];
      if (body is Map && body['data'] is List) {
        raw = body['data'] as List;
      } else if (body is List) {
        raw = body;
      }

      if (mounted) {
        setState(() {
          _records = raw
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to load $_title: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openDetail(Map<String, dynamic> item) {
    final isLab = widget.module == 'lab_cases';
    final isSterilization = widget.module == 'sterilization_logs';
    final heading =
        (item['patientName'] ??
                item['batchCode'] ??
                item['cycleNumber'] ??
                item['action'] ??
                item['title'] ??
                item['id'] ??
                'Record')
            .toString();
    final status = (item['stage'] ?? item['status'] ?? '').toString();
    final fields = <HospitalDetailField>[
      if (isLab && (item['caseCode'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Case Code',
          value: item['caseCode'].toString(),
          icon: Icons.tag_rounded,
        ),
      if (item['patientName'] != null &&
          item['patientName'].toString().isNotEmpty)
        HospitalDetailField(
          label: 'Patient Name',
          value: [
            item['patientName'].toString(),
            if ((item['patientRegNo'] ?? '').toString().isNotEmpty)
              '(${item['patientRegNo']})',
          ].join(' '),
          icon: Icons.person_outline_rounded,
        ),
      if (isLab && (item['doctorName'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Prescribing Doctor',
          value: item['doctorName'].toString(),
          icon: Icons.medical_services_outlined,
        ),
      if (item['caseType'] != null && item['caseType'].toString().isNotEmpty)
        HospitalDetailField(
          label: 'Prosthesis / Case Type',
          value: item['caseType'].toString(),
          icon: Icons.biotech_outlined,
        ),
      if (isLab && (item['toothNumber'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Tooth Number(s)',
          value: item['toothNumber'].toString(),
          icon: Icons.grid_on_rounded,
        ),
      if (isLab && (item['shade'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Shade',
          value: item['shade'].toString(),
          icon: Icons.palette_outlined,
        ),
      if (isLab && (item['labName'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Dental Lab',
          value: item['labName'].toString(),
          icon: Icons.local_hospital_outlined,
        ),
      if (isLab && (item['labFee'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Lab Fee',
          value: '₹${item['labFee']}',
          icon: Icons.currency_rupee_rounded,
        ),
      if (isLab && (item['sentDate'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Sent Date',
          value: item['sentDate'].toString(),
          icon: Icons.event_outlined,
        ),
      if (isLab && (item['dueDate'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Expected Due Date',
          value: item['dueDate'].toString(),
          icon: Icons.event_available_outlined,
        ),
      if (isSterilization &&
          (item['batchCode'] ?? item['cycleNumber'] ?? '')
              .toString()
              .isNotEmpty)
        HospitalDetailField(
          label: 'Batch / Cycle Code',
          value: (item['batchCode'] ?? item['cycleNumber']).toString(),
          icon: Icons.qr_code_2_rounded,
        ),
      if (isSterilization &&
          (item['autoclaveUnit'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Autoclave Unit',
          value: item['autoclaveUnit'].toString(),
          icon: Icons.cleaning_services_outlined,
        ),
      if (isSterilization && (item['operatory'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Operatory / Location',
          value: item['operatory'].toString(),
          icon: Icons.meeting_room_outlined,
        ),
      if (isSterilization && (item['cycleType'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Cycle Program',
          value: item['cycleType'].toString(),
          icon: Icons.tune_rounded,
        ),
      if (isSterilization &&
          ((item['temperatureC'] ?? '').toString().isNotEmpty ||
              (item['holdMinutes'] ?? '').toString().isNotEmpty))
        HospitalDetailField(
          label: 'Temp / Pressure / Hold',
          value:
              '${item['temperatureC'] ?? '-'}°C • ${item['pressureBar'] ?? '-'} bar • ${item['holdMinutes'] ?? '-'} min',
          icon: Icons.thermostat_rounded,
        ),
      if (isSterilization &&
          (item['chemicalIndicator'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Chemical Indicator',
          value: item['chemicalIndicator'].toString(),
          icon: Icons.verified_outlined,
        ),
      if (isSterilization &&
          (item['sporeTestStatus'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Spore Test',
          value: item['sporeTestStatus'].toString(),
          icon: Icons.science_outlined,
        ),
      if (item['operatorName'] != null &&
          item['operatorName'].toString().isNotEmpty)
        HospitalDetailField(
          label: 'Operator / Staff',
          value: item['operatorName'].toString(),
          icon: Icons.badge_outlined,
        ),
      if (isSterilization &&
          (item['instrumentPacks'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Instrument Packs',
          value: item['instrumentPacks'].toString(),
          icon: Icons.inventory_2_outlined,
        ),
      if (isSterilization && (item['cycleDate'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Cycle Date',
          value: item['cycleDate'].toString(),
          icon: Icons.calendar_today_outlined,
        ),
      if (isSterilization && (item['expiryDate'] ?? '').toString().isNotEmpty)
        HospitalDetailField(
          label: 'Expiry Date',
          value: item['expiryDate'].toString(),
          icon: Icons.event_busy_outlined,
        ),
      if (item['actorName'] != null || item['module'] != null)
        HospitalDetailField(
          label: 'Actor / Module',
          value: '${item['actorName'] ?? ''} • ${item['module'] ?? ''}'.trim(),
          icon: Icons.security_outlined,
        ),
      if (item['createdAt'] != null)
        HospitalDetailField(
          label: 'Created At',
          value: item['createdAt'].toString(),
          icon: Icons.schedule_rounded,
        ),
    ];

    HospitalDetailSheet.show(
      context,
      title: heading,
      subtitle: _title,
      badge: status.isNotEmpty ? status : null,
      icon: _moduleIcon,
      fields: fields,
      notes: (item['notes'] ?? item['details'] ?? '').toString(),
      actions: [
        if (isLab)
          FilledButton.tonalIcon(
            onPressed: () {
              Navigator.of(context).pop();
              LabCaseAttachmentsSheet.showAttachments(
                context,
                labCase: item,
                readOnly: !_canMutate,
              );
            },
            icon: const Icon(Icons.view_in_ar_rounded, size: 18),
            label: const Text('3D Scans (.STL)'),
          ),
        if (isLab)
          FilledButton.tonalIcon(
            onPressed: () {
              Navigator.of(context).pop();
              _openLabSketchAwbSheet(item);
            },
            icon: const Icon(Icons.local_shipping_outlined, size: 18),
            label: const Text('Prep/Shade & AWB'),
          ),
        if (_canMutate) ...[
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              _openRecordEditor(item);
            },
            icon: const Icon(Icons.edit_rounded, size: 18),
            label: const Text('Edit Record'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () {
              Navigator.of(context).pop();
              _deleteRecord(item);
            },
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete'),
          ),
        ],
      ],
    );
  }

  Future<void> _openRecordEditor([Map<String, dynamic>? existing]) async {
    if (!_canMutate) return;
    if (widget.module != 'audit_logs' &&
        _patients.isEmpty &&
        _doctors.isEmpty &&
        _staffMembers.isEmpty) {
      await _loadReferenceOptions();
      if (!mounted) return;
    }

    final isLab = widget.module == 'lab_cases';
    final todayIso = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dateStamp = DateFormat('yyMMdd').format(DateTime.now());
    final seq = '${_records.length + 1}'.padLeft(3, '0');
    var submitting = false;

    if (isLab) {
      final caseCodeCtrl = TextEditingController(
        text: (existing?['caseCode'] ?? 'LC-$dateStamp-$seq').toString(),
      );
      var patientId = (existing?['patientId'] ?? '').toString();
      var patientRegNo = (existing?['patientRegNo'] ?? '').toString();
      var globalPatientId = (existing?['globalPatientId'] ?? '').toString();
      var patientPhone = (existing?['patientPhone'] ?? '').toString();
      final patientNameCtrl = TextEditingController(
        text: (existing?['patientName'] ?? existing?['title'] ?? '').toString(),
      );
      final toothCtrl = TextEditingController(
        text: (existing?['toothNumber'] ?? '').toString(),
      );
      final labNameCtrl = TextEditingController(
        text: (existing?['labName'] ?? '').toString(),
      );
      final labFeeCtrl = TextEditingController(
        text: (existing?['labFee'] ?? '').toString(),
      );
      final sentDateCtrl = TextEditingController(
        text: (existing?['sentDate'] ?? todayIso).toString(),
      );
      final dueDateCtrl = TextEditingController(
        text: (existing?['dueDate'] ?? '').toString(),
      );
      final notesCtrl = TextEditingController(
        text: (existing?['notes'] ?? existing?['details'] ?? '').toString(),
      );

      final doctorNames = _doctors
          .map(_resolvePersonName)
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      var doctorName = _pickInitialValue(existing?['doctorName'], '');
      final doctorOptions = _mergeOptions(doctorNames, doctorName);
      if (doctorName.isEmpty && doctorOptions.isNotEmpty) {
        doctorName = doctorOptions.first;
      }

      var caseType = _pickInitialValue(
        existing?['caseType'],
        _labCaseTypes.first,
      );
      final caseTypeOptions = _mergeOptions(_labCaseTypes, caseType);
      if (!caseTypeOptions.contains(caseType)) {
        caseType = caseTypeOptions.first;
      }

      var shade = _pickInitialValue(existing?['shade'], 'A2');
      final shadeOptions = _mergeOptions(_labShades, shade);

      var stage = _pickInitialValue(
        existing?['stage'] ?? existing?['status'],
        'Sent to Lab',
      );
      final stageOptions = _mergeOptions(_labCaseStages, stage);

      final saved =
          await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            backgroundColor: Colors.transparent,
            builder: (ctx) {
              return StatefulBuilder(
                builder: (ctx, setModalState) {
                  final tokens = _sheetThemeTokens(ctx);
                  final theme = Theme.of(ctx);
                  final scheme = theme.colorScheme;
                  final inputTextStyle = theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  );

                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.of(ctx).viewInsets.bottom,
                    ),
                    child: SafeArea(
                      top: false,
                      child: Container(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(ctx).size.height * 0.9,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.sheetBg,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                          border: Border(
                            top: BorderSide(color: tokens.borderColor),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildModalHeader(
                              ctx,
                              icon: Icons.biotech_rounded,
                              title: existing == null
                                  ? 'New Lab Case'
                                  : 'Update Lab Case',
                              subtitle: 'Prosthesis specs, VITA shade & dental lab schedule',
                              sectionBg: tokens.sectionBg,
                              borderColor: tokens.borderColor,
                              isDark: tokens.isDark,
                            ),
                            Flexible(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  14,
                                  16,
                                  16,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildModalSection(
                                      ctx,
                                      title: 'Case & Patient',
                                      icon: Icons.badge_outlined,
                                      sectionBg: tokens.sectionBg,
                                      borderColor: tokens.borderColor,
                                      children: [
                                        TextField(
                                          style: inputTextStyle,
                                          controller: caseCodeCtrl,
                                          decoration: _modalInputDecoration(
                                            ctx,
                                            label: 'Case Code *',
                                            hint: 'e.g. LC-261221-001',
                                            icon: Icons.tag_rounded,
                                            fillColor: tokens.fieldFill,
                                            borderColor: tokens.borderColor,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        TextField(
                                          style: inputTextStyle,
                                          controller: patientNameCtrl,
                                          readOnly: _patients.isNotEmpty,
                                          decoration: _modalInputDecoration(
                                            ctx,
                                            label: 'Patient Name *',
                                            hint: _patients.isNotEmpty
                                                ? 'Tap to select patient'
                                                : 'Enter patient name',
                                            icon: Icons.person_outline_rounded,
                                            fillColor: tokens.fieldFill,
                                            borderColor: tokens.borderColor,
                                            suffixIcon: IconButton(
                                              tooltip: 'Select Patient',
                                              icon: Icon(
                                                Icons.person_search_rounded,
                                                color: scheme.primary,
                                              ),
                                              onPressed: () async {
                                                final picked =
                                                    await _pickPatientDialog(
                                                      ctx,
                                                      patientNameCtrl.text,
                                                    );
                                                if (picked != null) {
                                                  setModalState(() {
                                                    patientId =
                                                        (picked['patientId'] ??
                                                                '')
                                                            .toString();
                                                    patientRegNo =
                                                        (picked['patientRegNo'] ??
                                                                '')
                                                            .toString();
                                                    globalPatientId =
                                                        (picked['globalPatientId'] ??
                                                                '')
                                                            .toString();
                                                    patientPhone =
                                                        (picked['patientPhone'] ??
                                                                '')
                                                            .toString();
                                                    patientNameCtrl.text =
                                                        (picked['patientName'] ??
                                                                '')
                                                            .toString();
                                                  });
                                                }
                                              },
                                            ),
                                          ),
                                          onTap: _patients.isEmpty
                                              ? null
                                              : () async {
                                                  final picked =
                                                      await _pickPatientDialog(
                                                        ctx,
                                                        patientNameCtrl.text,
                                                      );
                                                  if (picked != null) {
                                                    setModalState(() {
                                                      patientId =
                                                          (picked['patientId'] ??
                                                                  '')
                                                              .toString();
                                                      patientRegNo =
                                                          (picked['patientRegNo'] ??
                                                                  '')
                                                              .toString();
                                                      globalPatientId =
                                                          (picked['globalPatientId'] ??
                                                                  '')
                                                              .toString();
                                                      patientPhone =
                                                          (picked['patientPhone'] ??
                                                                  '')
                                                              .toString();
                                                      patientNameCtrl.text =
                                                          (picked['patientName'] ??
                                                                  '')
                                                              .toString();
                                                    });
                                                  }
                                                },
                                        ),
                                        if (doctorOptions.isNotEmpty) ...[
                                          const SizedBox(height: 12),
                                          DropdownButtonFormField<String>(
                                            style: inputTextStyle,
                                            initialValue: doctorName.isEmpty
                                                ? null
                                                : doctorName,
                                            isExpanded: true,
                                            dropdownColor: tokens.sheetBg,
                                            decoration: _modalInputDecoration(
                                              ctx,
                                              label: 'Prescribing Doctor',
                                              icon: Icons
                                                  .medical_services_outlined,
                                              fillColor: tokens.fieldFill,
                                              borderColor: tokens.borderColor,
                                            ),
                                            items: doctorOptions
                                                .map(
                                                  (d) => DropdownMenuItem(
                                                    value: d,
                                                    child: Text(
                                                      d,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                )
                                                .toList(),
                                            onChanged: (v) {
                                              if (v != null) {
                                                setModalState(
                                                  () => doctorName = v,
                                                );
                                              }
                                            },
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    _buildModalSection(
                                      ctx,
                                      title: 'Prosthesis & Shade',
                                      icon: Icons.palette_outlined,
                                      sectionBg: tokens.sectionBg,
                                      borderColor: tokens.borderColor,
                                      children: [
                                        DropdownButtonFormField<String>(
                                          style: inputTextStyle,
                                          initialValue: caseType,
                                          isExpanded: true,
                                          dropdownColor: tokens.sheetBg,
                                          decoration: _modalInputDecoration(
                                            ctx,
                                            label: 'Prosthesis / Case Type *',
                                            icon: Icons.biotech_outlined,
                                            fillColor: tokens.fieldFill,
                                            borderColor: tokens.borderColor,
                                          ),
                                          items: caseTypeOptions
                                              .map(
                                                (s) => DropdownMenuItem(
                                                  value: s,
                                                  child: Text(
                                                    s,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: (v) {
                                            if (v != null) {
                                              setModalState(() => caseType = v);
                                            }
                                          },
                                        ),
                                        const SizedBox(height: 12),
                                        Row(
                                          children: [
                                            Expanded(
                                              flex: 3,
                                              child: TextField(
                                                style: inputTextStyle,
                                                controller: toothCtrl,
                                                decoration:
                                                    _modalInputDecoration(
                                                      ctx,
                                                      label: 'Tooth Number(s)',
                                                      hint: 'e.g. 16, 26',
                                                      icon:
                                                          Icons.grid_on_rounded,
                                                      fillColor:
                                                          tokens.fieldFill,
                                                      borderColor:
                                                          tokens.borderColor,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              flex: 2,
                                              child:
                                                  DropdownButtonFormField<
                                                    String
                                                  >(
                                                    style: inputTextStyle,
                                                    initialValue: shade,
                                                    isExpanded: true,
                                                    dropdownColor:
                                                        tokens.sheetBg,
                                                    decoration:
                                                        _modalInputDecoration(
                                                          ctx,
                                                          label: 'Shade',
                                                          fillColor:
                                                              tokens.fieldFill,
                                                          borderColor: tokens
                                                              .borderColor,
                                                        ),
                                                    items: shadeOptions
                                                        .map(
                                                          (s) =>
                                                              DropdownMenuItem(
                                                                value: s,
                                                                child: Text(s),
                                                              ),
                                                        )
                                                        .toList(),
                                                    onChanged: (v) {
                                                      if (v != null) {
                                                        setModalState(
                                                          () => shade = v,
                                                        );
                                                      }
                                                    },
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    _buildModalSection(
                                      ctx,
                                      title: 'Lab, Dates & Workflow',
                                      icon: Icons.local_hospital_outlined,
                                      sectionBg: tokens.sectionBg,
                                      borderColor: tokens.borderColor,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              flex: 2,
                                              child: TextField(
                                                style: inputTextStyle,
                                                controller: labNameCtrl,
                                                decoration:
                                                    _modalInputDecoration(
                                                      ctx,
                                                      label:
                                                          'Dental Lab Name *',
                                                      hint: 'Lab partner name',
                                                      icon: Icons
                                                          .storefront_outlined,
                                                      fillColor:
                                                          tokens.fieldFill,
                                                      borderColor:
                                                          tokens.borderColor,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: TextField(
                                                style: inputTextStyle,
                                                controller: labFeeCtrl,
                                                keyboardType:
                                                    const TextInputType.numberWithOptions(
                                                      decimal: true,
                                                    ),
                                                inputFormatters: [
                                                  FilteringTextInputFormatter.allow(
                                                    RegExp('[0-9.]'),
                                                  ),
                                                ],
                                                decoration:
                                                    _modalInputDecoration(
                                                      ctx,
                                                      label: 'Lab Fee',
                                                      hint: '₹',
                                                      fillColor:
                                                          tokens.fieldFill,
                                                      borderColor:
                                                          tokens.borderColor,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: TextField(
                                                style: inputTextStyle,
                                                controller: sentDateCtrl,
                                                readOnly: true,
                                                decoration: _modalInputDecoration(
                                                  ctx,
                                                  label: 'Sent Date',
                                                  fillColor: tokens.fieldFill,
                                                  borderColor:
                                                      tokens.borderColor,
                                                  suffixIcon: const Icon(
                                                    Icons
                                                        .calendar_today_outlined,
                                                    size: 17,
                                                  ),
                                                ),
                                                onTap: () async {
                                                  final picked =
                                                      await _pickIsoDate(
                                                        ctx,
                                                        sentDateCtrl.text,
                                                      );
                                                  if (picked != null) {
                                                    setModalState(
                                                      () => sentDateCtrl.text =
                                                          picked,
                                                    );
                                                  }
                                                },
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: TextField(
                                                style: inputTextStyle,
                                                controller: dueDateCtrl,
                                                readOnly: true,
                                                decoration: _modalInputDecoration(
                                                  ctx,
                                                  label: 'Expected Due Date',
                                                  fillColor: tokens.fieldFill,
                                                  borderColor:
                                                      tokens.borderColor,
                                                  suffixIcon: const Icon(
                                                    Icons
                                                        .event_available_outlined,
                                                    size: 17,
                                                  ),
                                                ),
                                                onTap: () async {
                                                  final picked =
                                                      await _pickIsoDate(
                                                        ctx,
                                                        dueDateCtrl.text,
                                                      );
                                                  if (picked != null) {
                                                    setModalState(
                                                      () => dueDateCtrl.text =
                                                          picked,
                                                    );
                                                  }
                                                },
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        DropdownButtonFormField<String>(
                                          style: inputTextStyle,
                                          initialValue: stage,
                                          isExpanded: true,
                                          dropdownColor: tokens.sheetBg,
                                          decoration: _modalInputDecoration(
                                            ctx,
                                            label: 'Workflow Stage *',
                                            icon: Icons.timeline_rounded,
                                            fillColor: tokens.fieldFill,
                                            borderColor: tokens.borderColor,
                                          ),
                                          items: stageOptions
                                              .map(
                                                (s) => DropdownMenuItem(
                                                  value: s,
                                                  child: Text(
                                                    s,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: (v) {
                                            if (v != null) {
                                              setModalState(() => stage = v);
                                            }
                                          },
                                        ),
                                        const SizedBox(height: 12),
                                        TextField(
                                          style: inputTextStyle,
                                          controller: notesCtrl,
                                          maxLines: 2,
                                          decoration: _modalInputDecoration(
                                            ctx,
                                            label: 'Notes / Instructions',
                                            hint: 'Occlusal clearance, margin notes, special prep...',
                                            icon: Icons.notes_rounded,
                                            fillColor: tokens.fieldFill,
                                            borderColor: tokens.borderColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            _buildModalFooter(
                              ctx,
                              sheetBg: tokens.sheetBg,
                              borderColor: tokens.borderColor,
                              busy: submitting,
                              submitLabel: submitting
                                  ? 'Saving...'
                                  : (existing == null
                                        ? 'Save Lab Case'
                                        : 'Update'),
                              submitIcon: existing == null
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.check_rounded,
                              onSubmit: () async {
                                if (patientNameCtrl.text.trim().isEmpty ||
                                    labNameCtrl.text.trim().isEmpty) {
                                  Get.snackbar(
                                    'Validation',
                                    'Please select Patient Name and enter Dental Lab Name.',
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                  return;
                                }
                                setModalState(() => submitting = true);
                                try {
                                  final payload = <String, dynamic>{
                                    ...?existing,
                                    'caseCode': caseCodeCtrl.text.trim().isEmpty
                                        ? 'LC-$dateStamp-$seq'
                                        : caseCodeCtrl.text.trim(),
                                    if (patientId.isNotEmpty)
                                      'patientId': patientId,
                                    if (patientRegNo.isNotEmpty)
                                      'patientRegNo': patientRegNo,
                                    if (globalPatientId.isNotEmpty)
                                      'globalPatientId': globalPatientId,
                                    if (patientPhone.isNotEmpty)
                                      'patientPhone': patientPhone,
                                    'patientName': patientNameCtrl.text.trim(),
                                    'doctorName': doctorName,
                                    'toothNumber': toothCtrl.text.trim(),
                                    'caseType': caseType,
                                    'shade': shade,
                                    'labName': labNameCtrl.text.trim(),
                                    'labFee': labFeeCtrl.text.trim(),
                                    'sentDate': sentDateCtrl.text.trim(),
                                    'dueDate': dueDateCtrl.text.trim(),
                                    'stage': stage,
                                    'status': stage,
                                    'notes': notesCtrl.text.trim(),
                                    'createdAt':
                                        existing?['createdAt'] ??
                                        DateTime.now().toIso8601String(),
                                    'updatedAt': DateTime.now()
                                        .toIso8601String(),
                                  };

                                  final url = existing == null
                                      ? '${ApiEndpoints.clinicalOpsBase}/${widget.module}'
                                      : '${ApiEndpoints.clinicalOpsBase}/${widget.module}/${Uri.encodeComponent(existing['id'].toString())}';
                                  final reqOpts = Options(
                                    validateStatus: (s) =>
                                        s != null && s <= 500,
                                    extra: const {'suppressErrorPage': true},
                                  );
                                  final res = existing == null
                                      ? await _api.post(
                                          url,
                                          data: payload,
                                          options: reqOpts,
                                        )
                                      : await _api.put(
                                          url,
                                          data: payload,
                                          options: reqOpts,
                                        );
                                  final body = res.data;
                                  final okStatus =
                                      res.statusCode != null &&
                                      res.statusCode! < 300 &&
                                      !(body is Map && body['status'] == false);

                                  if (okStatus) {
                                    if (ctx.mounted) {
                                      Navigator.of(ctx).pop(true);
                                    }
                                  } else {
                                    Get.snackbar(
                                      'Error',
                                      ApiServices.extractErrorMessage(body),
                                      snackPosition: SnackPosition.BOTTOM,
                                    );
                                  }
                                } on DioException catch (e) {
                                  Get.snackbar(
                                    'Error',
                                    ApiServices.extractErrorMessage(
                                      e.response?.data,
                                      fallback:
                                          e.message ??
                                          'Failed to save lab case',
                                    ),
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                } catch (e) {
                                  Get.snackbar(
                                    'Error',
                                    'Failed to save lab case: $e',
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                } finally {
                                  if (ctx.mounted) {
                                    setModalState(() => submitting = false);
                                  }
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ).whenComplete(() {
            caseCodeCtrl.dispose();
            patientNameCtrl.dispose();
            toothCtrl.dispose();
            labNameCtrl.dispose();
            labFeeCtrl.dispose();
            sentDateCtrl.dispose();
            dueDateCtrl.dispose();
            notesCtrl.dispose();
          });

      if (saved == true) {
        Get.snackbar(
          existing == null ? 'Lab Case Added' : 'Lab Case Updated',
          existing == null
              ? 'New lab case record saved.'
              : 'Lab case changes updated successfully.',
          snackPosition: SnackPosition.BOTTOM,
        );
        await _loadRecords();
      }
      return;
    }

    // Sterilization Logs modal (Web Parity)
    final batchCtrl = TextEditingController(
      text: _pickInitialValue(
        existing?['batchCode'] ?? existing?['cycleNumber'],
        'ST-$dateStamp-$seq',
      ),
    );
    var autoclaveUnit = _pickInitialValue(
      existing?['autoclaveUnit'],
      _autoclaveUnits.first,
    );
    final unitOptions = _mergeOptions(_autoclaveUnits, autoclaveUnit);

    var operatory = _pickInitialValue(
      existing?['operatory'],
      _operatories.first,
    );
    final operatoryOptions = _mergeOptions(_operatories, operatory);

    var cycleType = _pickInitialValue(
      existing?['cycleType'],
      _cycleTypes.first,
    );
    final cycleTypeOptions = _mergeOptions(_cycleTypes, cycleType);

    final tempCtrl = TextEditingController(
      text: _pickInitialValue(existing?['temperatureC'], '134'),
    );
    final pressureCtrl = TextEditingController(
      text: _pickInitialValue(existing?['pressureBar'], '2.1'),
    );
    final holdCtrl = TextEditingController(
      text: _pickInitialValue(existing?['holdMinutes'], '18'),
    );

    var chemicalIndicator = _pickInitialValue(
      existing?['chemicalIndicator'],
      'Pass',
    );
    final chemicalOptions = _mergeOptions(_indicatorOptions, chemicalIndicator);

    var sporeTestStatus = _pickInitialValue(
      existing?['sporeTestStatus'],
      'Pending',
    );
    final sporeOptions = _mergeOptions(_sporeOptions, sporeTestStatus);

    final operatorNames = <String>{
      ..._staffMembers.map(_resolvePersonName).where((s) => s.isNotEmpty),
      ..._doctors.map(_resolvePersonName).where((s) => s.isNotEmpty),
    }.toList();
    var selectedOperator = _pickInitialValue(
      existing?['operatorName'],
      _auth.currentUser?.name ?? '',
    );
    final operatorOptions = _mergeOptions(operatorNames, selectedOperator);
    final operatorCtrl = TextEditingController(text: selectedOperator);

    final packsCtrl = TextEditingController(
      text: (existing?['instrumentPacks'] ?? '').toString(),
    );
    final expiryDefault = DateFormat('yyyy-MM-dd')
        .format(DateTime.now().add(const Duration(days: 30)));
    final cycleDateCtrl = TextEditingController(
      text: _pickInitialValue(existing?['cycleDate'], todayIso),
    );
    final expiryDateCtrl = TextEditingController(
      text: _pickInitialValue(existing?['expiryDate'], expiryDefault),
    );
    final notesCtrl = TextEditingController(
      text: (existing?['notes'] ?? existing?['details'] ?? '').toString(),
    );

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                20,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.85,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        existing == null
                            ? 'New Sterilization Log'
                            : 'Update Sterilization Log',
                        style: Theme.of(ctx).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: batchCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Batch / Cycle Code *',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: autoclaveUnit,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Autoclave Unit *',
                              ),
                              items: unitOptions
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => autoclaveUnit = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: operatory,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Operatory',
                              ),
                              items: operatoryOptions
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => operatory = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: cycleType,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Cycle Program *',
                        ),
                        items: cycleTypeOptions
                            .map(
                              (s) => DropdownMenuItem(value: s, child: Text(s)),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => cycleType = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: tempCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Temp (°C)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: pressureCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Pressure (bar)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: holdCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Hold (min)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: chemicalIndicator,
                              decoration: const InputDecoration(
                                labelText: 'Chemical Indicator',
                              ),
                              items: chemicalOptions
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => chemicalIndicator = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: sporeTestStatus,
                              decoration: const InputDecoration(
                                labelText: 'Spore Test',
                              ),
                              items: sporeOptions
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => sporeTestStatus = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (operatorOptions.isNotEmpty)
                        DropdownButtonFormField<String>(
                          initialValue: selectedOperator.isEmpty
                              ? null
                              : selectedOperator,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Operator / Staff',
                          ),
                          items: operatorOptions
                              .map(
                                (s) =>
                                    DropdownMenuItem(value: s, child: Text(s)),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setModalState(() {
                                selectedOperator = v;
                                operatorCtrl.text = v;
                              });
                            }
                          },
                        )
                      else
                        TextField(
                          controller: operatorCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Operator / Staff',
                          ),
                        ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: packsCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Instrument Packs *',
                          hintText: 'e.g. 4 surgical pouches, 2 ortho trays',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: cycleDateCtrl,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Cycle Date',
                                suffixIcon: Icon(
                                  Icons.calendar_today,
                                  size: 18,
                                ),
                              ),
                              onTap: () async {
                                final picked = await _pickIsoDate(
                                  ctx,
                                  cycleDateCtrl.text,
                                );
                                if (picked != null) {
                                  setModalState(
                                    () => cycleDateCtrl.text = picked,
                                  );
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: expiryDateCtrl,
                              readOnly: true,
                              decoration: const InputDecoration(
                                labelText: 'Expiry Date',
                                suffixIcon: Icon(Icons.event_busy, size: 18),
                              ),
                              onTap: () async {
                                final picked = await _pickIsoDate(
                                  ctx,
                                  expiryDateCtrl.text,
                                );
                                if (picked != null) {
                                  setModalState(
                                    () => expiryDateCtrl.text = picked,
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: notesCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Notes / Details',
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: submitting
                            ? null
                            : () async {
                                if (batchCtrl.text.trim().isEmpty ||
                                    packsCtrl.text.trim().isEmpty) {
                                  Get.snackbar(
                                    'Validation',
                                    'Batch / Cycle Code and Instrument Packs are required.',
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                  return;
                                }
                                setModalState(() => submitting = true);
                                try {
                                  final derivedStatus =
                                      chemicalIndicator == 'Fail' ||
                                          sporeTestStatus == 'Fail'
                                      ? 'Failed'
                                      : (sporeTestStatus == 'Pending'
                                            ? 'Pending'
                                            : 'Passed');
                                  final batch = batchCtrl.text.trim();
                                  final nowIso = DateTime.now()
                                      .toIso8601String();
                                  final payload = <String, dynamic>{
                                    ...?existing,
                                    'batchCode': batch,
                                    'cycleNumber': batch,
                                    'autoclaveUnit': autoclaveUnit,
                                    'operatory': operatory,
                                    'cycleType': cycleType,
                                    'temperatureC': tempCtrl.text.trim(),
                                    'pressureBar': pressureCtrl.text.trim(),
                                    'holdMinutes': holdCtrl.text.trim(),
                                    'chemicalIndicator': chemicalIndicator,
                                    'sporeTestStatus': sporeTestStatus,
                                    'operatorName': operatorCtrl.text.trim(),
                                    'instrumentPacks': packsCtrl.text.trim(),
                                    'cycleDate': cycleDateCtrl.text.trim(),
                                    'expiryDate': expiryDateCtrl.text.trim(),
                                    'status': derivedStatus,
                                    'notes': notesCtrl.text.trim(),
                                    'createdAt':
                                        existing?['createdAt'] ?? nowIso,
                                    'updatedAt': nowIso,
                                  };

                                  final url = existing == null
                                      ? '${ApiEndpoints.clinicalOpsBase}/${widget.module}'
                                      : '${ApiEndpoints.clinicalOpsBase}/${widget.module}/${Uri.encodeComponent(existing['id'].toString())}';
                                  final reqOpts = Options(
                                    validateStatus: (s) =>
                                        s != null && s <= 500,
                                    extra: const {'suppressErrorPage': true},
                                  );
                                  final res = existing == null
                                      ? await _api.post(
                                          url,
                                          data: payload,
                                          options: reqOpts,
                                        )
                                      : await _api.put(
                                          url,
                                          data: payload,
                                          options: reqOpts,
                                        );
                                  final body = res.data;
                                  final okStatus =
                                      res.statusCode != null &&
                                      res.statusCode! < 300 &&
                                      !(body is Map && body['status'] == false);

                                  if (okStatus) {
                                    if (ctx.mounted) {
                                      Navigator.of(ctx).pop(true);
                                    }
                                  } else {
                                    Get.snackbar(
                                      'Error',
                                      ApiServices.extractErrorMessage(body),
                                      snackPosition: SnackPosition.BOTTOM,
                                    );
                                  }
                                } on DioException catch (e) {
                                  Get.snackbar(
                                    'Error',
                                    ApiServices.extractErrorMessage(
                                      e.response?.data,
                                      fallback:
                                          e.message ??
                                          'Failed to save sterilization log',
                                    ),
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                } catch (e) {
                                  Get.snackbar(
                                    'Error',
                                    'Failed to save sterilization log: $e',
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                } finally {
                                  if (ctx.mounted) {
                                    setModalState(() => submitting = false);
                                  }
                                }
                              },
                        child: Text(
                          submitting
                              ? 'Saving...'
                              : (existing == null ? 'Save Log' : 'Update'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      Get.snackbar(
        existing == null
            ? 'Sterilization Log Saved'
            : 'Sterilization Log Updated',
        existing == null
            ? 'New sterilization cycle recorded.'
            : 'Sterilization log changes updated successfully.',
        snackPosition: SnackPosition.BOTTOM,
      );
      await _loadRecords();
    }
  }

  ({
    bool isDark,
    bool pureDark,
    Color sheetBg,
    Color sectionBg,
    Color fieldFill,
    Color borderColor,
  })
  _sheetThemeTokens(BuildContext ctx) {
    final theme = Theme.of(ctx);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    return (
      isDark: isDark,
      pureDark: pureDark,
      sheetBg: pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface,
      sectionBg: pureDark
          ? AppTheme.pureDarkContainerHigh
          : scheme.surfaceContainerHighest.withValues(
              alpha: isDark ? 0.35 : 0.32,
            ),
      fieldFill: pureDark ? AppTheme.pureDarkBackgroundColor : scheme.surface,
      borderColor: pureDark
          ? AppTheme.pureDarkBorderColor
          : scheme.outlineVariant,
    );
  }

  Widget _buildModalHeader(
    BuildContext ctx, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color sectionBg,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(ctx);
    final scheme = theme.colorScheme;
    return Column(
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
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: isDark ? 0.18 : 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: scheme.primary, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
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
                onPressed: () => Navigator.of(ctx).pop(),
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
      ],
    );
  }

  Widget _buildModalSection(
    BuildContext ctx, {
    required String title,
    required IconData icon,
    required Color sectionBg,
    required Color borderColor,
    required List<Widget> children,
  }) {
    final theme = Theme.of(ctx);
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

  InputDecoration _modalInputDecoration(
    BuildContext ctx, {
    required String label,
    required Color fillColor,
    required Color borderColor,
    String? hint,
    IconData? icon,
    Widget? suffixIcon,
  }) {
    final scheme = Theme.of(ctx).colorScheme;
    return InputDecoration(
      labelText: label,
      hintText: hint,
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
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
      filled: true,
      fillColor: fillColor,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }

  Widget _buildModalFooter(
    BuildContext ctx, {
    required Color sheetBg,
    required Color borderColor,
    required bool busy,
    required String submitLabel,
    required IconData submitIcon,
    required VoidCallback onSubmit,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: sheetBg,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: busy ? null : () => Navigator.of(ctx).pop(),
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
              onPressed: busy ? null : onSubmit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(submitIcon, size: 18),
              label: Text(
                submitLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openLabSketchAwbSheet(Map<String, dynamic> labCase) async {
    final caseId = '${labCase['id'] ?? ''}';
    if (caseId.isEmpty) return;
    var marginType = 'Chamfer';
    var ponticDesign = 'Modified Ridge Lap';
    var cervicalShade = 'A3';
    var middleShade = '${labCase['shade'] ?? 'A2'}';
    var incisalShade = 'A1';
    final courierCtrl = TextEditingController();
    final awbCtrl = TextEditingController();
    var awbStatus = 'Label Created';

    try {
      final path = ApiEndpoints.labCaseSketchAwb.replaceAll('{id}', caseId);
      final res = await _api.get(path);
      final d = res.data is Map ? res.data['data'] : null;
      if (d is Map) {
        marginType = _pickInitialValue(d['margin_type'], marginType);
        ponticDesign = _pickInitialValue(d['pontic_design'], ponticDesign);
        cervicalShade = _pickInitialValue(d['cervical_shade'], cervicalShade);
        middleShade = _pickInitialValue(d['middle_shade'], middleShade);
        incisalShade = _pickInitialValue(d['incisal_shade'], incisalShade);
        courierCtrl.text = '${d['courier_name'] ?? ''}';
        awbCtrl.text = '${d['awb_number'] ?? ''}';
        awbStatus = _pickInitialValue(d['awb_status'], awbStatus);
      }
    } catch (_) {}

    if (!mounted) {
      courierCtrl.dispose();
      awbCtrl.dispose();
      return;
    }

    const marginPresets = [
      'Chamfer',
      'Heavy Chamfer',
      'Shoulder',
      'Feather Edge',
      'Vertiprep',
    ];
    const ponticPresets = [
      'Modified Ridge Lap',
      'Ovate',
      'Sanitary / Hygienic',
      'Conical',
      'N/A (Single Crown)',
    ];
    const awbStatusPresets = [
      'Label Created',
      'Picked Up',
      'In Transit to Lab',
      'In Transit to Clinic',
      'Delivered',
    ];
    const courierQuickChips = ['BlueDart', 'DTDC', 'Delhivery', 'Lab Runner'];

    final marginOptions = _mergeOptions(marginPresets, marginType);
    final ponticOptions = _mergeOptions(ponticPresets, ponticDesign);
    final cervicalOptions = _mergeOptions(_labShades, cervicalShade);
    final middleOptions = _mergeOptions(_labShades, middleShade);
    final incisalOptions = _mergeOptions(_labShades, incisalShade);
    final awbStatusOptions = _mergeOptions(awbStatusPresets, awbStatus);
    final caseCode = _pickInitialValue(
      labCase['caseCode'] ?? labCase['case_code'],
      caseId,
    );

    var saving = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final tokens = _sheetThemeTokens(ctx);
          final theme = Theme.of(ctx);
          final scheme = theme.colorScheme;
          final inputTextStyle = theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          );

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SafeArea(
              top: false,
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.9,
                ),
                decoration: BoxDecoration(
                  color: tokens.sheetBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  border: Border(top: BorderSide(color: tokens.borderColor)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildModalHeader(
                      ctx,
                      icon: Icons.local_shipping_outlined,
                      title: 'Prep/Shade & Courier AWB',
                      subtitle: '$caseCode • Margin, 3-zone shade & logistics',
                      sectionBg: tokens.sectionBg,
                      borderColor: tokens.borderColor,
                      isDark: tokens.isDark,
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildModalSection(
                              ctx,
                              title: 'Crown Prep & Pontic Design',
                              icon: Icons.architecture_rounded,
                              sectionBg: tokens.sectionBg,
                              borderColor: tokens.borderColor,
                              children: [
                                DropdownButtonFormField<String>(
                                  style: inputTextStyle,
                                  initialValue: marginType,
                                  isExpanded: true,
                                  dropdownColor: tokens.sheetBg,
                                  decoration: _modalInputDecoration(
                                    ctx,
                                    label: 'Crown Prep Margin',
                                    icon: Icons.straighten_rounded,
                                    fillColor: tokens.fieldFill,
                                    borderColor: tokens.borderColor,
                                  ),
                                  items: marginOptions
                                      .map(
                                        (e) => DropdownMenuItem(
                                          value: e,
                                          child: Text(e),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setSheet(() => marginType = v);
                                    }
                                  },
                                ),
                                const SizedBox(height: 12),
                                DropdownButtonFormField<String>(
                                  style: inputTextStyle,
                                  initialValue: ponticDesign,
                                  isExpanded: true,
                                  dropdownColor: tokens.sheetBg,
                                  decoration: _modalInputDecoration(
                                    ctx,
                                    label: 'Pontic Design',
                                    icon: Icons.view_module_outlined,
                                    fillColor: tokens.fieldFill,
                                    borderColor: tokens.borderColor,
                                  ),
                                  items: ponticOptions
                                      .map(
                                        (e) => DropdownMenuItem(
                                          value: e,
                                          child: Text(e),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setSheet(() => ponticDesign = v);
                                    }
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildModalSection(
                              ctx,
                              title: '3-Zone Shade Map (VITA)',
                              icon: Icons.palette_outlined,
                              sectionBg: tokens.sectionBg,
                              borderColor: tokens.borderColor,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tokens.fieldFill,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: tokens.borderColor,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 14,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          gradient: const LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Color(0xFFD9B99B),
                                              Color(0xFFEDD9C0),
                                              Color(0xFFFDF5EB),
                                            ],
                                          ),
                                          border: Border.all(
                                            color: tokens.borderColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Cervical: $cervicalShade  •  Middle: $middleShade  •  Incisal: $incisalShade',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: DropdownButtonFormField<String>(
                                        style: inputTextStyle,
                                        initialValue: cervicalShade,
                                        isExpanded: true,
                                        dropdownColor: tokens.sheetBg,
                                        decoration: _modalInputDecoration(
                                          ctx,
                                          label: 'Cervical',
                                          fillColor: tokens.fieldFill,
                                          borderColor: tokens.borderColor,
                                        ),
                                        items: cervicalOptions
                                            .map(
                                              (s) => DropdownMenuItem(
                                                value: s,
                                                child: Text(s),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) {
                                            setSheet(() => cervicalShade = v);
                                          }
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: DropdownButtonFormField<String>(
                                        style: inputTextStyle,
                                        initialValue: middleShade,
                                        isExpanded: true,
                                        dropdownColor: tokens.sheetBg,
                                        decoration: _modalInputDecoration(
                                          ctx,
                                          label: 'Middle',
                                          fillColor: tokens.fieldFill,
                                          borderColor: tokens.borderColor,
                                        ),
                                        items: middleOptions
                                            .map(
                                              (s) => DropdownMenuItem(
                                                value: s,
                                                child: Text(s),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) {
                                            setSheet(() => middleShade = v);
                                          }
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: DropdownButtonFormField<String>(
                                        style: inputTextStyle,
                                        initialValue: incisalShade,
                                        isExpanded: true,
                                        dropdownColor: tokens.sheetBg,
                                        decoration: _modalInputDecoration(
                                          ctx,
                                          label: 'Incisal',
                                          fillColor: tokens.fieldFill,
                                          borderColor: tokens.borderColor,
                                        ),
                                        items: incisalOptions
                                            .map(
                                              (s) => DropdownMenuItem(
                                                value: s,
                                                child: Text(s),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) {
                                            setSheet(() => incisalShade = v);
                                          }
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildModalSection(
                              ctx,
                              title: 'Courier & AWB Tracking',
                              icon: Icons.local_shipping_outlined,
                              sectionBg: tokens.sectionBg,
                              borderColor: tokens.borderColor,
                              children: [
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: courierQuickChips.map((name) {
                                      final selected =
                                          courierCtrl.text
                                              .trim()
                                              .toLowerCase() ==
                                          name.toLowerCase();
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: ChoiceChip(
                                          label: Text(name),
                                          selected: selected,
                                          showCheckmark: false,
                                          backgroundColor: tokens.fieldFill,
                                          selectedColor: scheme.primary
                                              .withValues(alpha: 0.14),
                                          side: BorderSide(
                                            color: selected
                                                ? scheme.primary
                                                : tokens.borderColor,
                                          ),
                                          labelStyle: TextStyle(
                                            fontSize: 12,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            color: selected
                                                ? scheme.primary
                                                : scheme.onSurface,
                                          ),
                                          onSelected: (_) {
                                            HapticUtils.selection();
                                            setSheet(
                                              () => courierCtrl.text = name,
                                            );
                                          },
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  style: inputTextStyle,
                                  controller: courierCtrl,
                                  onChanged: (_) => setSheet(() {}),
                                  decoration: _modalInputDecoration(
                                    ctx,
                                    label: 'Courier Partner',
                                    hint: 'e.g. BlueDart / DTDC',
                                    icon: Icons.delivery_dining_outlined,
                                    fillColor: tokens.fieldFill,
                                    borderColor: tokens.borderColor,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  style: inputTextStyle,
                                  controller: awbCtrl,
                                  decoration: _modalInputDecoration(
                                    ctx,
                                    label: 'AWB Tracking Number',
                                    hint: 'Enter waybill / tracking ID',
                                    icon: Icons.qr_code_2_rounded,
                                    fillColor: tokens.fieldFill,
                                    borderColor: tokens.borderColor,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                DropdownButtonFormField<String>(
                                  style: inputTextStyle,
                                  initialValue: awbStatus,
                                  isExpanded: true,
                                  dropdownColor: tokens.sheetBg,
                                  decoration: _modalInputDecoration(
                                    ctx,
                                    label: 'Courier Status',
                                    icon: Icons.route_rounded,
                                    fillColor: tokens.fieldFill,
                                    borderColor: tokens.borderColor,
                                  ),
                                  items: awbStatusOptions
                                      .map(
                                        (e) => DropdownMenuItem(
                                          value: e,
                                          child: Text(e),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setSheet(() => awbStatus = v);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    _buildModalFooter(
                      ctx,
                      sheetBg: tokens.sheetBg,
                      borderColor: tokens.borderColor,
                      busy: saving,
                      submitLabel: saving
                          ? 'Saving...'
                          : 'Save Prep/Shade & AWB',
                      submitIcon: Icons.check_circle_outline_rounded,
                      onSubmit: () async {
                        setSheet(() => saving = true);
                        try {
                          final path = ApiEndpoints.labCaseSketchAwb.replaceAll(
                            '{id}',
                            caseId,
                          );
                          final res = await _api.put(
                            path,
                            data: {
                              'margin_type': marginType,
                              'pontic_design': ponticDesign,
                              'cervical_shade': cervicalShade,
                              'middle_shade': middleShade,
                              'incisal_shade': incisalShade,
                              'courier_name': courierCtrl.text.trim(),
                              'awb_number': awbCtrl.text.trim(),
                              'awb_status': awbStatus,
                            },
                          );
                          final body = res.data;
                          final ok =
                              res.statusCode != null &&
                              res.statusCode! < 300 &&
                              !(body is Map && body['status'] == false);
                          if (!ok) {
                            Get.snackbar(
                              'Error',
                              ApiServices.extractErrorMessage(body),
                              snackPosition: SnackPosition.BOTTOM,
                            );
                            return;
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          Get.snackbar(
                            'Saved',
                            'Lab prep/shade & courier AWB updated.',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        } catch (e) {
                          Get.snackbar(
                            'Error',
                            'Failed to update Prep/Shade & AWB: $e',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        } finally {
                          if (ctx.mounted) setSheet(() => saving = false);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      courierCtrl.dispose();
      awbCtrl.dispose();
    });
  }

  Future<void> _deleteRecord(Map<String, dynamic> record) async {
    final id = record['id']?.toString();
    if (id == null || !_canMutate) return;

    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Delete Record?'),
        content: const Text('Are you sure you want to delete this record?'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final response = await _api.delete(
        '${ApiEndpoints.clinicalOpsBase}/${widget.module}/$id',
      );
      if (response.statusCode != null && response.statusCode! < 300) {
        await _loadRecords();
      } else {
        Get.snackbar(
          'Error',
          ApiServices.extractErrorMessage(response.data),
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Delete failed: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  List<Map<String, dynamic>> get _filteredRecords {
    var list = _records;
    if (widget.module == 'audit_logs' && _auditCategory != 'all') {
      list = list.where((r) {
        final cat = (r['category'] ?? r['module'] ?? '')
            .toString()
            .toLowerCase();
        return cat == _auditCategory;
      }).toList();
    }
    if (_searchQuery.trim().isEmpty) return list;
    final q = _searchQuery.trim().toLowerCase();
    return list
        .where((r) => r.values.any((v) => '$v'.toLowerCase().contains(q)))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredRecords;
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

    return Scaffold(
      drawer: widget.embedded ? null : RoleBasedDrawer.forScreen(context),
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
        title: Text(_title),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: borderColor.withValues(alpha: 0.6),
          ),
        ),
        actions: [
          if (widget.module == 'lab_cases' && !_auth.isPatient)
            AppBarActionButton(
              icon: Icons.link_rounded,
              tooltip: 'External Lab Partners & Portals',
              onPressed: () {
                HapticUtils.selection();
                LabCaseAttachmentsSheet.showPartners(context);
              },
            ),
          if (widget.embedded) ...[
            if (widget.module == 'lab_cases' && !_auth.isPatient)
              const SizedBox(width: 8),
            const AppBarNotificationButton(),
          ],
          // Preserved Refresh action for reuse:
          // AppBarActionButton(
          //   icon: Icons.refresh_rounded,
          //   tooltip: 'Refresh',
          //   onPressed: () {
          //     HapticUtils.selection();
          //     _loadRecords();
          //   },
          // ),
          if (widget.embedded ||
              (widget.module == 'lab_cases' && !_auth.isPatient))
            const SizedBox(width: 12),
        ],
      ),
      floatingActionButton: _canMutate
          ? FloatingActionButton.extended(
              onPressed: _openRecordEditor,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Entry'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: HospitalSearchField(
              hintText: 'Search $_title...',
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          if (widget.module == 'audit_logs') ...[
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                itemCount: _auditCategories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final cat = _auditCategories[idx];
                  final id = cat['id']!;
                  final label = cat['label']!;
                  final count = id == 'all'
                      ? _records.length
                      : _records
                            .where(
                              (r) =>
                                  (r['category'] ?? r['module'] ?? '')
                                      .toString()
                                      .toLowerCase() ==
                                  id,
                            )
                            .length;
                  final selected = _auditCategory == id;
                  return ChoiceChip(
                    label: Text('$label ($count)'),
                    selected: selected,
                    showCheckmark: false,
                    backgroundColor: cardColor,
                    selectedColor: scheme.primary.withValues(alpha: 0.14),
                    side: BorderSide(
                      color: selected ? scheme.primary : borderColor,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    onSelected: (_) {
                      HapticUtils.selection();
                      setState(() => _auditCategory = id);
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: scheme.secondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Audit trail records are read-only and immutable.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 340),
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: AppTheme.errorColor.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.error_outline_rounded,
                                color: AppTheme.errorColor,
                                size: 28,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: _loadRecords,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      HapticUtils.medium();
                      await _loadRecords();
                    },
                    child: items.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 80),
                              HospitalEmptyState(
                                icon: _moduleIcon,
                                title: 'No $_title found',
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 80),
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = items[index];
                              final heading =
                                  (item['patientName'] ??
                                          item['batchCode'] ??
                                          item['cycleNumber'] ??
                                          item['summary'] ??
                                          item['action'] ??
                                          item['title'] ??
                                          item['id'] ??
                                          'Record')
                                      .toString();
                              final subParts = widget.module == 'lab_cases'
                                  ? [
                                      (item['caseCode'] ?? '').toString(),
                                      (item['caseType'] ?? '').toString(),
                                      (item['labName'] ?? '').toString(),
                                      (item['dueDate'] ?? '').toString(),
                                    ]
                                  : widget.module == 'sterilization_logs'
                                  ? [
                                      (item['autoclaveUnit'] ?? '').toString(),
                                      (item['operatory'] ?? '').toString(),
                                      (item['operatorName'] ?? '').toString(),
                                      (item['cycleDate'] ?? '').toString(),
                                    ]
                                  : [
                                      (item['category'] ?? item['module'] ?? '')
                                          .toString(),
                                      (item['actorName'] ?? '').toString(),
                                      (item['timestamp'] ??
                                              item['createdAt'] ??
                                              '')
                                          .toString(),
                                    ];
                              final status =
                                  (item['stage'] ?? item['status'] ?? '')
                                      .toString();
                              final subLine = subParts
                                  .where((s) => s.trim().isNotEmpty)
                                  .join(' • ');

                              final card = Material(
                                color: cardColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(color: borderColor),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: ListTile(
                                  onTap: () {
                                    HapticUtils.light();
                                    _openDetail(item);
                                  },
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  leading: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: scheme.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      _moduleIcon,
                                      color: scheme.primary,
                                      size: 21,
                                    ),
                                  ),
                                  title: Text(
                                    heading,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                      subLine.isNotEmpty
                                          ? subLine
                                          : (item['createdAt'] ?? '')
                                                .toString(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (status.isNotEmpty) ...[
                                        ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 120,
                                          ),
                                          child: HospitalStatusBadge(
                                            label: status,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                      ],
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 20,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                              if (!_canMutate) return card;
                              return Dismissible(
                                key: ValueKey(
                                  '${widget.module}_${item['id'] ?? index}',
                                ),
                                background: Container(
                                  alignment: Alignment.centerLeft,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primaryContainer,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.edit_rounded,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onPrimaryContainer,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Edit',
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onPrimaryContainer,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                secondaryBackground: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .errorContainer,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Delete',
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onErrorContainer,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        Icons.delete_outline_rounded,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onErrorContainer,
                                      ),
                                    ],
                                  ),
                                ),
                                confirmDismiss: (direction) async {
                                  if (direction ==
                                      DismissDirection.startToEnd) {
                                    HapticUtils.medium();
                                    await _openRecordEditor(item);
                                    return false;
                                  }
                                  HapticUtils.heavy();
                                  await _deleteRecord(item);
                                  return false;
                                },
                                child: card,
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
