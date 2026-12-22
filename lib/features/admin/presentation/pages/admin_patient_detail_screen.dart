import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../../core/utils/treatment_formatter.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../dicom/data/api/dicom_api_service.dart';
import '../../../dicom/presentation/widgets/dicom_viewer_sheet.dart';
import '../../../patients/patient_payments_content.dart';
import '../../../patients/presentation/widgets/patient_consents_notes_tab.dart';
import '../../../patients/presentation/widgets/patient_estimates_insurance_tab.dart';
import '../../../patients/presentation/widgets/patient_safety_alerts_banner.dart';
import '../../../phase2/presentation/pages/specialty_vitals_screen.dart';
import '../../../phase2/presentation/widgets/lab_case_attachments_sheet.dart';
import '../../../shared/widgets/app_avatar.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/medical_reports_section.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';
import '../../../treatments/presentation/widgets/patient_diagnosis_treatment_tab.dart';
import '../controllers/admin_patient_controller.dart';
import 'patient_list_management.dart';

class AdminPatientDetailScreen extends StatefulWidget {
  const AdminPatientDetailScreen({required this.patient, super.key});

  final Map<String, dynamic> patient;

  @override
  State<AdminPatientDetailScreen> createState() =>
      _AdminPatientDetailScreenState();
}

class _AdminPatientDetailScreenState extends State<AdminPatientDetailScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final AdminPatientController _patientController = Get.put(
    AdminPatientController(),
  );

  late final TabController _tabController;
  late Map<String, dynamic> _patient;

  bool _loading = true;
  bool _uploadingDicom = false;
  bool _generatingAi = false;
  String? _aiSummary;
  String? _aiError;

  List<Map<String, dynamic>> _medicalRecords = [];
  List<Map<String, dynamic>> _appointments = [];
  List<Map<String, dynamic>> _prescriptions = [];
  List<Map<String, dynamic>> _prescriptionPaymentGroups = [];
  List<WebTreatmentPaymentItem> _treatmentPayments = [];
  List<Map<String, dynamic>> _payments = [];
  List<Map<String, dynamic>> _labCases = [];
  List<Map<String, dynamic>> _dicomFiles = [];
  int _medicalReportsCount = 0;

  @override
  void initState() {
    super.initState();
    _patient = Map<String, dynamic>.from(widget.patient);
    _tabController = TabController(length: 11, vsync: this);
    _loadAllDetails();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  int get _patientId => int.tryParse(_patient['id']?.toString() ?? '') ?? 0;

  String get _globalId =>
      (_patient['global_patient_id'] ?? _patient['patient_unique_id'] ?? '')
          .toString()
          .trim();

  String get _regNo =>
      (_patient['patient_reg_no'] ?? _patient['registration_number'] ?? '')
          .toString()
          .trim();

  String get _fullName {
    final full =
        '${_patient['first_name'] ?? ''} ${_patient['surname'] ?? _patient['sur_name'] ?? ''}'
            .trim();
    if (full.isNotEmpty) return full;
    return (_patient['name'] ?? 'Patient').toString().trim();
  }

  Future<void> _loadAllDetails() async {
    setState(() => _loading = true);
    final pid = _patientId;
    final phoneTail = (_patient['phone'] ?? '').toString().replaceAll(
      RegExp(r'\D'),
      '',
    );
    final phoneLast10 = phoneTail.length >= 10
        ? phoneTail.substring(phoneTail.length - 10)
        : phoneTail;
    final hospitalId = _auth.activeHospitalId ?? 1;

    try {
      final needsProfileHydration =
          pid > 0 &&
          ((_patient['dob'] ?? '').toString().trim().isEmpty ||
              (_patient['gender'] ?? '').toString().trim().isEmpty);
      if (needsProfileHydration) {
        final patListRes = await _safeGet(ApiEndpoints.getPatientList);
        final matchedPat = _extractList(
          patListRes,
        ).firstWhereOrNull((row) => int.tryParse('${row['id'] ?? ''}') == pid);
        if (matchedPat != null && mounted) {
          _patient = {..._patient, ...matchedPat};
        }
      }

      final results = await Future.wait([
        _safeGet(ApiEndpoints.getMedicalRecords),
        _safeGet(ApiEndpoints.getAppointmentList),
        _safePost(ApiEndpoints.patientPrescriptionListMapping, {
          'patient_id': _globalId.startsWith('UHID')
              ? _globalId
              : (pid > 0 ? pid : _globalId),
        }),
        _safeGet(
          ApiEndpoints.patientPaymentHistory.replaceAll('{id}', '$pid'),
          queryParameters: {'hospital_id': hospitalId},
        ),
        _safeGet(ApiEndpoints.clinicalOpsLabCases),
        _safeGet(
          ApiEndpoints.getPatientDicomFiles.replaceAll(
            '{id}',
            pid > 0 ? '$pid' : _globalId,
          ),
        ),
      ]);

      // 1. Medical records filtered by patient_id
      final rawMed = _extractList(results[0]);
      _medicalRecords = rawMed.where((m) {
        final mp = m['patient_id']?.toString();
        return pid > 0 && mp == '$pid';
      }).toList();

      // 2. Appointments filtered by patient_id or global_patient_id
      final rawAppt = _extractList(results[1]);
      _appointments = rawAppt.where((a) {
        final apId = a['patient_id']?.toString();
        final apGlobal = a['global_patient_id']?.toString() ?? '';
        return (pid > 0 && apId == '$pid') ||
            (_globalId.isNotEmpty && apGlobal == _globalId);
      }).toList();

      // 3. Prescriptions (handles grouped {date, prescription: [...]} or flat)
      final rawPresc = _extractList(results[2]);
      _prescriptionPaymentGroups = rawPresc;
      final flatPresc = <Map<String, dynamic>>[];
      for (final entry in rawPresc) {
        if (entry['prescription'] is List) {
          final groupDate = (entry['date'] ?? '').toString();
          for (final item in (entry['prescription'] as List)) {
            if (item is Map) {
              flatPresc.add({
                ...Map<String, dynamic>.from(item),
                if (groupDate.isNotEmpty) 'group_date': groupDate,
              });
            }
          }
        } else {
          flatPresc.add(entry);
        }
      }
      _prescriptions = flatPresc;

      // 4. Payments + Treatment Dues (web list_payment_trans parity)
      final payRes = results[3];
      var parsedPayments = _extractList(payRes);
      if (parsedPayments.isEmpty) {
        final fallbackPay = await _safeGet(ApiEndpoints.paymentList);
        parsedPayments = _extractList(fallbackPay).where((p) {
          final source = '${p['source'] ?? ''}'.toLowerCase();
          final pPid = p['patient_id']?.toString() ?? '';
          final matchesPatient =
              (pid > 0 && pPid == '$pid') ||
              (_globalId.isNotEmpty && pPid == _globalId);
          return source == 'online' && matchesPatient;
        }).toList();
      }
      _payments = parsedPayments;

      final lookupPatientId = pid > 0 ? pid : _globalId;
      if ('$lookupPatientId'.isNotEmpty) {
        final transRes = await _safePost(ApiEndpoints.listPaymentTrans, {
          'patient_id': lookupPatientId,
          'hospital_id': hospitalId,
        });
        _treatmentPayments = extractTreatmentPayments(transRes);
      } else {
        _treatmentPayments = const [];
      }

      // 5. Lab Cases filtered for this patient
      _labCases = _extractList(results[4]).where((c) {
        final cid = (c['patientId'] ?? '').toString();
        final creg = (c['patientRegNo'] ?? '').toString();
        final cphone = (c['patientPhone'] ?? '').toString().replaceAll(
          RegExp(r'\D'),
          '',
        );
        return (pid > 0 && cid == '$pid') ||
            (_globalId.isNotEmpty && (cid == _globalId || creg == _globalId)) ||
            (_regNo.isNotEmpty && creg == _regNo) ||
            (phoneLast10.isNotEmpty && cphone.endsWith(phoneLast10));
      }).toList();

      // 6. DICOM files
      _dicomFiles = _extractList(results[5]);
      if (_dicomFiles.isEmpty && pid > 0 && _globalId.isNotEmpty) {
        final altDicom = await _safeGet(
          ApiEndpoints.getPatientDicomFiles.replaceAll('{id}', _globalId),
        );
        _dicomFiles = _extractList(altDicom);
      }

      // 7. Pre-fetch Medical Reports count badge
      if (pid > 0) {
        final repRes = await _safePost(ApiEndpoints.getPatientMedicalReport, {
          'patient_id': pid,
        });
        _medicalReportsCount = _extractList(repRes).length;
      }
    } catch (_) {
      // Graceful fallback; partial tabs remain accessible
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<dynamic> _safeGet(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final res = await _api.get(path, queryParameters: queryParameters);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _safePost(String path, Map<String, dynamic> data) async {
    try {
      final res = await _api.post(path, data: data);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>> _extractList(dynamic body) {
    if (body is List) {
      return body.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    if (body is Map) {
      final data =
          body['data'] ??
          body['files'] ??
          body['dicom_files'] ??
          body['records'];
      if (data is List) {
        return data.whereType<Map>().map(Map<String, dynamic>.from).toList();
      }
      if (data is Map && data['data'] is List) {
        return (data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    }
    return [];
  }

  Future<void> _generateAiSummary() async {
    final targetId = _globalId.isNotEmpty
        ? _globalId
        : (_patientId > 0 ? '$_patientId' : _regNo);
    if (targetId.isEmpty) return;

    setState(() {
      _generatingAi = true;
      _aiError = null;
    });
    try {
      final summary = await _patientController.generateAiSummary(targetId);
      if (mounted) {
        setState(() => _aiSummary = summary);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _aiError = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _generatingAi = false);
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
    final isActive = _patient['status'] == 1;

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
              'Patient Profile',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              _globalId.isNotEmpty ? '$_fullName • $_globalId' : _fullName,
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
            tooltip: 'Edit Patient',
            icon: Icons.edit_outlined,
            isAccent: true,
            onPressed: () async {
              HapticUtils.light();
              await AddPatientHelper.addPatientSheet(
                context,
                patientData: _patient,
              );
              final patientId = _patient['id']?.toString();
              if (patientId != null &&
                  Get.isRegistered<AdminPatientController>()) {
                final match = Get.find<AdminPatientController>()
                    .adminPatientList
                    .firstWhereOrNull(
                      (p) => p is Map && p['id']?.toString() == patientId,
                    );
                if (match is Map && mounted) {
                  setState(() => _patient = Map<String, dynamic>.from(match));
                }
              }
            },
          ),
          // Preserved Refresh action for reuse:
          // const SizedBox(width: 8),
          // AppBarActionButton(
          //   tooltip: 'Refresh',
          //   icon: Icons.refresh_rounded,
          //   onPressed: () {
          //     HapticUtils.light();
          //     _loadAllDetails();
          //   },
          // ),
          const SizedBox(width: 12),
        ],
      ),
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  // Hero Patient Header (matches frontend patientdetail.jsx)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: pureDark
                            ? const [Color(0xFF0F213E), Color(0xFF091426)]
                            : isDark
                            ? const [Color(0xFF162B4D), Color(0xFF0F1F38)]
                            : [scheme.primary, const Color(0xFF0EA5E9)],
                      ),
                      border: Border.all(
                        color: pureDark
                            ? AppTheme.pureDarkBorderColor
                            : Colors.white.withValues(
                                alpha: isDark ? 0.14 : 0.16,
                              ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AppAvatar(
                              imageUrl: _patient['image'],
                              name: _fullName,
                              size: 56,
                              enablePreview: true,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.22,
                              ),
                              foregroundColor: Colors.white,
                              borderColor: Colors.white.withValues(alpha: 0.4),
                              borderWidth: 1.5,
                              fontSize: 22,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _fullName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      if (_globalId.isNotEmpty) _globalId,
                                      if (_regNo.isNotEmpty) 'Reg: $_regNo',
                                    ].join(' • '),
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    (isActive
                                            ? AppTheme.successColor
                                            : AppTheme.warningColor)
                                        .withValues(alpha: 0.24),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                isActive ? 'Active' : 'Inactive',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            if ((_patient['phone'] ?? '').toString().isNotEmpty)
                              _HeroInfoChip(
                                icon: Icons.phone_rounded,
                                label: _patient['phone'].toString(),
                              ),
                            if ((_patient['email'] ?? '').toString().isNotEmpty)
                              _HeroInfoChip(
                                icon: Icons.email_outlined,
                                label: _patient['email'].toString(),
                              ),
                            _HeroInfoChip(
                              icon: Icons.person_outline_rounded,
                              label:
                                  '${_patient['age'] ?? '-'} yrs • ${_patient['gender'] ?? '-'}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Material(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              HapticUtils.selection();
                              Get.toNamed(
                                AppConstants.referralsRoute,
                                arguments: {
                                  'patientId': _patientId > 0
                                      ? _patientId
                                      : _globalId,
                                },
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.35),
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.swap_horiz_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Refer to Branch',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(width: 4),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Compact Demographics Strip
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      children: [
                        _DemoRow(
                          icon: Icons.cake_outlined,
                          label: 'DOB / Profession',
                          value: [
                            if ((_patient['dob'] ?? '').toString().isNotEmpty)
                              formatAppointmentDate(_patient['dob']),
                            if ((_patient['profession'] ?? '')
                                .toString()
                                .isNotEmpty)
                              _patient['profession'].toString(),
                          ].join(' • '),
                        ),
                        Divider(height: 16, color: borderColor),
                        _DemoRow(
                          icon: Icons.location_on_outlined,
                          label: 'Address',
                          value: (_patient['address'] ?? '-').toString(),
                        ),
                        if ((_patient['primary_contact_name'] ?? '')
                            .toString()
                            .isNotEmpty) ...[
                          Divider(height: 16, color: borderColor),
                          _DemoRow(
                            icon: Icons.contact_emergency_outlined,
                            label: 'Emergency Contact',
                            value:
                                '${_patient['primary_contact_name']} (${_patient['relationship'] ?? '-'}) • ${_patient['contact_mobile'] ?? '-'}',
                          ),
                        ],
                      ],
                    ),
                  ),
                  PatientSafetyAlertsBanner(
                    patientId: _globalId.isNotEmpty ? _globalId : _patientId,
                    canManage: true,
                  ),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _PinnedTabBarDelegate(
              TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  const Tab(text: 'Overview & AI'),
                  const Tab(text: 'Treatments'),
                  Tab(text: 'Visits (${_appointments.length})'),
                  Tab(text: 'Prescriptions (${_prescriptions.length})'),
                  Tab(
                    text:
                        'Payments (${_treatmentPayments.length + _payments.length})',
                  ),
                  Tab(text: 'Lab Cases (${_labCases.length})'),
                  Tab(text: 'Reports ($_medicalReportsCount)'),
                  Tab(text: 'DICOM (${_dicomFiles.length})'),
                  const Tab(text: 'Consents & Notes'),
                  const Tab(text: 'Estimates & EMI'),
                  const Tab(text: 'Vitals & Specialty'),
                ],
              ),
            ),
          ),
        ],
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildOverviewAndMedicalTab(),
                  PatientDiagnosisTreatmentTab(
                    patientId: _patientId,
                    patientName: _fullName,
                    globalPatientId: _globalId,
                    patientAge: _resolvedPatientAge(),
                    onDataChanged: _loadAllDetails,
                  ),
                  _buildAppointmentsTab(),
                  _buildPrescriptionsTab(),
                  _buildPaymentsTab(),
                  _buildLabCasesTab(),
                  MedicalReportsSection(
                    patientId: _patientId,
                    onCountChanged: (c) {
                      if (mounted && c != _medicalReportsCount) {
                        setState(() => _medicalReportsCount = c);
                      }
                    },
                  ),
                  _buildDicomTab(),
                  PatientConsentsNotesTab(
                    patientId: _globalId.isNotEmpty ? _globalId : _patientId,
                    patientName: _fullName,
                    canSignNotes: true,
                  ),
                  PatientEstimatesInsuranceTab(
                    patientId: _patientId,
                    patientName: _fullName,
                    canManageBilling:
                        _auth.isAdmin || _auth.isAdminStaff || _auth.isStaff,
                  ),
                  SpecialtyVitalsScreen(patientId: _patientId, embedded: true),
                ],
              ),
      ),
    );
  }

  ({String day, String month}) _dateBadgeParts(dynamic rawDate) {
    final raw = (rawDate ?? '').toString().trim();
    final parsed = DateTime.tryParse(raw.split(' ').first);
    if (parsed != null) {
      return (
        day: DateFormat('dd').format(parsed),
        month: DateFormat('MMM').format(parsed).toUpperCase(),
      );
    }
    return (day: '--', month: 'DATE');
  }

  Widget _buildOverviewAndMedicalTab() {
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

    final quickMetrics = [
      (
        'Visits',
        '${_appointments.length}',
        Icons.event_note_rounded,
        2,
        scheme.primary,
      ),
      (
        'Rx',
        '${_prescriptions.length}',
        Icons.medication_rounded,
        3,
        AppTheme.tealAccent,
      ),
      (
        'Lab Cases',
        '${_labCases.length}',
        Icons.biotech_rounded,
        5,
        AppTheme.warningColor,
      ),
      (
        'DICOM',
        '${_dicomFiles.length}',
        Icons.view_in_ar_rounded,
        7,
        const Color(0xFF0EA5E9),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            for (var i = 0; i < quickMetrics.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Material(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      HapticUtils.selection();
                      _tabController.animateTo(quickMetrics[i].$4);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            quickMetrics[i].$3,
                            size: 18,
                            color: quickMetrics[i].$5,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            quickMetrics[i].$2,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                          Text(
                            quickMetrics[i].$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        // AI Clinical Summary Card (HTML parsed cleanly!)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: scheme.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'AI Clinical Summary',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _generatingAi ? null : _generateAiSummary,
                    icon: _generatingAi
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome, size: 16),
                    label: Text(_aiSummary == null ? 'Generate' : 'Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_generatingAi)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text('Analyzing patient history & prescriptions...'),
                  ),
                )
              else if (_aiError != null)
                Text(_aiError!, style: TextStyle(color: scheme.error))
              else if (_aiSummary != null && _aiSummary!.trim().isNotEmpty)
                HospitalFormattedSummary(rawSummary: _aiSummary!)
              else
                Text(
                  'Tap "Generate" to create a structured clinical overview from this patient\'s medical records, treatment plans, and prescriptions.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        HospitalSectionHeader(
          title: 'Medical History (${_medicalRecords.length})',
        ),
        const SizedBox(height: 8),
        if (_medicalRecords.isEmpty)
          const HospitalEmptyState(
            icon: Icons.medical_information_outlined,
            title: 'No general medical history recorded yet.',
          )
        else
          ..._medicalRecords.map((r) {
            final conditions = <String>[
              if ('${r['astjma'] ?? ''}' == '1' ||
                  '${r['astjma'] ?? ''}'.toLowerCase() == 'yes')
                'Asthma',
              if ('${r['diabets'] ?? ''}' == '1' ||
                  '${r['diabets'] ?? ''}'.toLowerCase() == 'yes')
                'Diabetes',
              if ('${r['heart_problem'] ?? ''}' == '1' ||
                  '${r['heart_problem'] ?? ''}'.toLowerCase() == 'yes')
                'Heart Condition',
              if ('${r['epilepsy'] ?? ''}' == '1' ||
                  '${r['epilepsy'] ?? ''}'.toLowerCase() == 'yes')
                'Epilepsy',
              if ('${r['blood_disease'] ?? ''}' == '1' ||
                  '${r['blood_disease'] ?? ''}'.toLowerCase() == 'yes')
                'Blood Disorder',
              if ('${r['jaundice'] ?? ''}' == '1' ||
                  '${r['jaundice'] ?? ''}'.toLowerCase() == 'yes')
                'Jaundice',
            ];
            final allergies = <String>[
              if ('${r['aspirin'] ?? ''}'.toLowerCase() == 'yes') 'Aspirin',
              if ('${r['sulfa'] ?? ''}'.toLowerCase() == 'yes') 'Sulfa',
              if ('${r['ibuprofen'] ?? ''}'.toLowerCase() == 'yes') 'Ibuprofen',
              if ('${r['penicilin'] ?? ''}'.toLowerCase() == 'yes')
                'Penicillin',
              if ('${r['local_aneshthetic'] ?? ''}'.toLowerCase() == 'yes')
                'Local Anesthetic',
              if ((r['mention_others'] ?? '').toString().trim().isNotEmpty)
                r['mention_others'].toString(),
            ];

            Widget buildPill(String text, Color accent) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.1),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: accent.withValues(alpha: 0.3)),
                ),
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? Color.lerp(accent, Colors.white, 0.28)
                        : accent,
                  ),
                ),
              );
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.assignment_ind_outlined,
                        size: 17,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          (r['med_ran_id'] ?? 'Medical Screening').toString(),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Conditions',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (conditions.isEmpty)
                    Text('None reported', style: theme.textTheme.bodySmall)
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: conditions
                          .map((c) => buildPill(c, AppTheme.warningColor))
                          .toList(),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    'Drug Allergies',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (allergies.isEmpty)
                    Text('None reported', style: theme.textTheme.bodySmall)
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: allergies
                          .map((a) => buildPill(a, AppTheme.errorColor))
                          .toList(),
                    ),
                  if ((r['medication'] ?? '').toString().trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Current Medication: ${r['medication']}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if ((r['other_conditions'] ?? '')
                      .toString()
                      .trim()
                      .isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Notes: ${r['other_conditions']}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildAppointmentsTab() {
    if (_appointments.isEmpty) {
      return const HospitalEmptyState(
        icon: Icons.event_busy_outlined,
        title: 'No visits found for this patient',
      );
    }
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

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _appointments.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final a = _appointments[idx];
        final treatment = formatTreatmentSummary(a);
        final doctor = formatDoctorName(
          a['doctor_name'] ?? a['doctor_first_name'],
        );
        final status = (a['appointment_status'] ?? 'Open').toString();
        final date = formatAppointmentDate(a['appointment_date']);
        final time = (a['appointment_time'] ?? '').toString();
        final badge = _dateBadgeParts(a['appointment_date']);

        return Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => HospitalDetailSheet.show(
              context,
              title: treatment,
              subtitle: a['appointment_id'] != null
                  ? 'Appointment ${a['appointment_id']}'
                  : doctor,
              badge: status,
              icon: Icons.event_note_rounded,
              fields: [
                HospitalDetailField(
                  label: 'Doctor',
                  value: doctor,
                  icon: Icons.medical_services_outlined,
                ),
                HospitalDetailField(
                  label: 'Date & Time',
                  value: '$date ${time.isNotEmpty ? '• $time' : ''}',
                  icon: Icons.schedule_rounded,
                ),
                if ((a['tooth_no'] ?? a['tooth_number'] ?? '')
                    .toString()
                    .trim()
                    .isNotEmpty)
                  HospitalDetailField(
                    label: 'Tooth / Region',
                    value: (a['tooth_no'] ?? a['tooth_number']).toString(),
                    icon: Icons.grid_on_rounded,
                  ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 54,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: isDark ? 0.16 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: scheme.primary.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          badge.day,
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          badge.month,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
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
                                treatment,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            HospitalStatusBadge(label: status),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          time.isNotEmpty ? '$doctor • $time' : doctor,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPrescriptionsTab() {
    if (_prescriptions.isEmpty) {
      return const HospitalEmptyState(
        icon: Icons.medication_outlined,
        title: 'No prescriptions recorded',
      );
    }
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

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _prescriptions.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final p = _prescriptions[idx];
        final med = (p['sub_name'] ?? p['medicine_name'] ?? 'Medicine')
            .toString();
        final qty = (p['quantity'] ?? '-').toString();
        final rawDate = p['group_date'] ?? p['created_at'];
        final date = formatAppointmentDate(rawDate);
        final badge = _dateBadgeParts(rawDate);
        final timing = [
          if ('${p['morning'] ?? ''}' == '1' || p['morning'] == true) 'M',
          if ('${p['afternoon'] ?? ''}' == '1' || p['afternoon'] == true) 'A',
          if ('${p['evening'] ?? ''}' == '1' || p['evening'] == true) 'E',
          if ('${p['night'] ?? ''}' == '1' || p['night'] == true) 'N',
        ].join('-');
        final subtitleParts = [
          if (timing.isNotEmpty) 'Dosage: $timing',
          if ((p['duration'] ?? '').toString().isNotEmpty)
            '${p['duration']} days',
          if (date.isNotEmpty) date,
        ];

        return Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => HospitalDetailSheet.show(
              context,
              title: med,
              subtitle: date.isNotEmpty ? 'Prescribed $date' : 'Prescription',
              badge: p['total_amt'] != null ? '₹${p['total_amt']}' : null,
              icon: Icons.medication_rounded,
              fields: [
                HospitalDetailField(
                  label: 'Quantity',
                  value: qty,
                  icon: Icons.format_list_numbered_rounded,
                ),
                if (timing.isNotEmpty)
                  HospitalDetailField(
                    label: 'Dosage (M-A-E-N)',
                    value: timing,
                    icon: Icons.schedule_rounded,
                  ),
                if ((p['duration'] ?? '').toString().isNotEmpty)
                  HospitalDetailField(
                    label: 'Duration',
                    value: '${p['duration']}',
                    icon: Icons.timelapse_rounded,
                  ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 54,
                    decoration: BoxDecoration(
                      color: AppTheme.tealAccent.withValues(
                        alpha: isDark ? 0.16 : 0.1,
                      ),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: AppTheme.tealAccent.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          badge.day == '--' ? 'RX' : badge.day,
                          style: const TextStyle(
                            color: AppTheme.tealAccent,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          badge.day == '--' ? 'MED' : badge.month,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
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
                                '$med (Qty: $qty)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (p['total_amt'] != null) ...[
                              const SizedBox(width: 8),
                              Text(
                                '₹${p['total_amt']}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitleParts.isNotEmpty
                              ? subtitleParts.join(' • ')
                              : 'Prescription entry',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  int? _resolvedPatientAge() {
    final direct = int.tryParse('${_patient['age'] ?? ''}'.trim());
    if (direct != null && direct >= 0) return direct;
    final dobRaw = (_patient['dob'] ?? _patient['date_of_birth'] ?? '')
        .toString()
        .trim();
    final dob = DateTime.tryParse(dobRaw);
    if (dob == null) return null;
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age < 0 ? 0 : age;
  }

  Widget _buildPaymentsTab() {
    return Column(
      children: [
        Expanded(
          child: PatientPaymentsContent(
            treatmentPayments: _treatmentPayments,
            onlineReceipts: _payments,
            prescriptionPaymentGroups: _prescriptionPaymentGroups,
            patientId: _patientId,
            patientName: _fullName,
            patientPhone: _patient['phone']?.toString(),
            patientEmail: _patient['email']?.toString(),
            hospitalId: _auth.activeHospitalId ?? 1,
            onPaymentSuccess: _loadAllDetails,
          ),
        ),
      ],
    );
  }

  Widget _buildLabCasesTab() {
    if (_labCases.isEmpty) {
      return const HospitalEmptyState(
        icon: Icons.biotech_outlined,
        title: 'No lab cases linked to this patient',
      );
    }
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

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _labCases.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final c = _labCases[idx];
        final title =
            (c['caseType'] ?? c['labName'] ?? c['title'] ?? 'Lab Case')
                .toString();
        final status = (c['status'] ?? c['stage'] ?? 'Pending').toString();
        final metaParts = [
          if ((c['caseCode'] ?? '').toString().trim().isNotEmpty)
            c['caseCode'].toString(),
          if ((c['labName'] ?? '').toString().trim().isNotEmpty)
            c['labName'].toString(),
          if ((c['notes'] ?? c['createdAt'] ?? '').toString().trim().isNotEmpty)
            (c['notes'] ?? c['createdAt']).toString(),
        ];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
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
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.biotech_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (metaParts.isNotEmpty)
                          Text(
                            metaParts.join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  HospitalStatusBadge(label: status),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () {
                    HapticUtils.light();
                    LabCaseAttachmentsSheet.showAttachments(
                      context,
                      labCase: c,
                    );
                  },
                  icon: const Icon(Icons.view_in_ar_rounded, size: 17),
                  label: const Text('3D Scans & Attachments'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickAndUploadDicom() async {
    final targetId = _patientId > 0
        ? _patientId
        : (_globalId.isNotEmpty ? _globalId : _patient['id']);
    if (targetId == null || '$targetId'.isEmpty) {
      Get.snackbar('Patient Missing', 'Unable to resolve patient identifier.');
      return;
    }

    final pickedFiles = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'dcm',
        'dicom',
        'dic',
        'png',
        'jpg',
        'jpeg',
        'webp',
      ],
    );
    if (pickedFiles.isEmpty) return;

    setState(() => _uploadingDicom = true);
    final dicomApi = DicomApiService(_api);
    var uploadedCount = 0;
    String? lastError;

    for (final picked in pickedFiles) {
      final path = picked.path;
      if (path == null || path.isEmpty) continue;
      final file = File(path);
      if (!file.existsSync()) continue;
      try {
        final res = await dicomApi.uploadDicomFile(
          file,
          targetId,
          'Mobile DICOM Upload',
        );
        if (res['status'] == false) {
          lastError = '${res['message'] ?? 'Upload failed'}';
        } else {
          uploadedCount++;
        }
      } catch (e) {
        lastError = e.toString();
      }
    }

    if (mounted) {
      setState(() => _uploadingDicom = false);
    }

    if (uploadedCount > 0) {
      Get.snackbar(
        'DICOM Uploaded',
        '$uploadedCount scan(s) uploaded successfully.',
        snackPosition: SnackPosition.BOTTOM,
      );
      await _loadAllDetails();
    } else if (lastError != null) {
      Get.snackbar(
        'Upload Failed',
        lastError,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    }
  }

  Widget _buildDicomTab() {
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

    final uploadBar = Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _uploadingDicom ? null : _pickAndUploadDicom,
              icon: _uploadingDicom
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.upload_file_rounded),
              label: Text(
                _uploadingDicom
                    ? 'Uploading Scan...'
                    : 'Upload DICOM / X-Ray Scan',
              ),
            ),
          ),
        ],
      ),
    );

    if (_dicomFiles.isEmpty) {
      return Column(
        children: [
          uploadBar,
          const Expanded(
            child: HospitalEmptyState(
              icon: Icons.image_search_outlined,
              title: 'No DICOM / Radiographic scans uploaded',
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        uploadBar,
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            itemCount: _dicomFiles.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, idx) {
              final f = _dicomFiles[idx];
              final title =
                  (f['filename'] ??
                          f['file_name'] ??
                          f['study_description'] ??
                          'DICOM Study')
                      .toString();
              return Material(
                color: cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: borderColor),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap: () {
                    HapticUtils.light();
                    DicomViewerSheet.show(context, f);
                  },
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.medical_services_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${f['modality'] ?? 'Dental'} • ${formatAppointmentDate(f['study_date'] ?? f['created_at'])}',
                  ),
                  trailing: Icon(
                    Icons.visibility_rounded,
                    color: scheme.primary,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HeroInfoChip extends StatelessWidget {
  const _HeroInfoChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.white.withValues(alpha: 0.9)),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

class _DemoRow extends StatelessWidget {
  const _DemoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 18,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 2),
              Text(
                value.trim().isEmpty ? '-' : value,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PinnedTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _PinnedTabBarDelegate(this.tabBar);
  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final surface = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : theme.colorScheme.surface;
    final border = pureDark
        ? AppTheme.pureDarkBorderColor
        : theme.colorScheme.outlineVariant;
    return Material(
      color: surface,
      elevation: overlapsContent ? 1 : 0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          tabBar,
          Divider(height: 0, thickness: 0.8, color: border),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedTabBarDelegate oldDelegate) => true;
}
