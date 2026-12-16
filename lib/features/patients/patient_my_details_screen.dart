import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/treatment_formatter.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../dicom/presentation/widgets/dicom_viewer_sheet.dart';
import '../phase2/presentation/widgets/lab_case_attachments_sheet.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/medical_reports_section.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../treatments/presentation/widgets/patient_diagnosis_treatment_tab.dart';
import 'patient_payments_content.dart';
import 'patient_profile_edit_sheet.dart';
import 'presentation/widgets/patient_consents_notes_tab.dart';
import 'presentation/widgets/patient_estimates_insurance_tab.dart';
import 'presentation/widgets/patient_safety_alerts_banner.dart';

/// Full Patient Clinical Record view (equivalent to frontend `/patients/UHID-...`)
/// supporting both UHID cross-branch lookup and numeric member ID records.
class PatientMyDetailsScreen extends StatefulWidget {
  const PatientMyDetailsScreen({
    super.key,
    this.initialTabIndex = 0,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final int initialTabIndex;
  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<PatientMyDetailsScreen> createState() => _PatientMyDetailsScreenState();
}

class _PatientMyDetailsScreenState extends State<PatientMyDetailsScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  late final TabController _tabController;
  bool _loading = true;
  bool _loadingAi = false;
  String? _aiSummary;

  Map<String, dynamic> _profile = {};
  List<Map<String, dynamic>> _treatments = [];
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
    var startTab = widget.initialTabIndex;
    if (Get.arguments is Map && Get.arguments['tabIndex'] is int) {
      startTab = Get.arguments['tabIndex'] as int;
    }
    _tabController = TabController(
      length: 9,
      vsync: this,
      initialIndex: startTab.clamp(0, 8),
    );
    _loadDetails();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  int get _memberId {
    final profId = int.tryParse('${_profile['id'] ?? ''}');
    if (profId != null && profId > 0) return profId;
    final selId = int.tryParse('${_auth.selectedMember?['id'] ?? ''}');
    if (selId != null && selId > 0) return selId;
    return _auth.currentUser?.id ?? 0;
  }

  String get _uhid {
    final raw =
        (_profile['global_patient_id'] ??
                _auth.selectedMember?['global_patient_id'] ??
                _auth.currentUser?.globalPatientId ??
                _auth.currentUser?.patientRegNo ??
                '')
            .toString()
            .trim();
    return raw;
  }

  Future<dynamic> _safeGet(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final res = await _api.get(
        path,
        queryParameters: queryParameters,
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      return res.data;
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _safePost(String path, Map<String, dynamic> data) async {
    try {
      final res = await _api.post(
        path,
        data: data,
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      return res.data;
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>> _extractList(dynamic body, [String? key]) {
    if (body is Map) {
      final target = key != null ? body[key] : body['data'];
      if (target is List) {
        return target.whereType<Map>().map(Map<String, dynamic>.from).toList();
      }
      if (body['data'] is Map &&
          key != null &&
          (body['data'] as Map)[key] is List) {
        return ((body['data'] as Map)[key] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    }
    if (body is List) {
      return body.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    return const [];
  }

  Future<void> _loadDetails() async {
    setState(() => _loading = true);
    try {
      final selected = _auth.selectedMember ?? <String, dynamic>{};
      final user = _auth.currentUser;
      final baseProfile = <String, dynamic>{
        if (user != null) ...{
          'id': selected['id'] ?? user.id,
          'first_name': selected['first_name'] ?? user.name,
          'surname': selected['surname'] ?? '',
          'email': selected['email'] ?? user.email,
          'phone': selected['phone'] ?? user.phone,
          'global_patient_id':
              selected['global_patient_id'] ?? user.globalPatientId,
          'patient_reg_no': selected['patient_reg_no'] ?? user.patientRegNo,
        },
        ...selected,
      };

      final uhid =
          (baseProfile['global_patient_id'] ??
                  baseProfile['patient_reg_no'] ??
                  '')
              .toString()
              .trim();

      // Enrich demographics via UHID endpoints when available
      if (uhid.isNotEmpty) {
        final globalResults = await Future.wait<dynamic>([
          _safeGet(ApiEndpoints.patientByGlobalId.replaceAll('{id}', uhid)),
          _safePost(ApiEndpoints.crossBranchPatientData, {
            'patient_id': uhid,
            'data_type': 'patient_info',
          }),
          _safePost(ApiEndpoints.crossBranchPatientData, {
            'patient_id': uhid,
            'data_type': 'diagnosis',
          }),
        ]);

        final gRes = globalResults[0];
        if (gRes is Map && gRes['data'] is Map) {
          for (final entry in (gRes['data'] as Map).entries) {
            if (entry.value != null && entry.value.toString() != 'null') {
              baseProfile['${entry.key}'] = entry.value;
            }
          }
        }

        final cRes = globalResults[1];
        if (cRes is Map && cRes['data'] is Map) {
          final cMap = Map<String, dynamic>.from(cRes['data'] as Map);
          final info = cMap['patient_info'] is Map
              ? Map<String, dynamic>.from(cMap['patient_info'] as Map)
              : cMap;
          for (final entry in info.entries) {
            if (entry.value != null && entry.value.toString() != 'null') {
              baseProfile[entry.key] = entry.value;
            }
          }
        }

        final diagRes = globalResults[2];
        if (diagRes is Map && diagRes['data'] is Map) {
          _treatments = _extractList(diagRes['data'], 'diagnosis_summary');
        }
      }

      _profile = baseProfile;
      final pid = _memberId;
      final paymentPatientLookup =
          uhid.isNotEmpty &&
              RegExp('^(UHID|WDC|TMP)', caseSensitive: false).hasMatch(uhid)
          ? uhid
          : (pid > 0 ? pid : uhid);
      final hospitalId =
          int.tryParse('${_profile['hospital_id'] ?? ''}') ??
          _auth.activeHospitalId ??
          1;

      final detailResults = await Future.wait<dynamic>([
        _safePost(ApiEndpoints.patientAppointmentList, {
          'patient_id': pid > 0 ? pid : uhid,
        }),
        _safePost(ApiEndpoints.patientPrescriptionListMapping, {
          'patient_id': uhid.startsWith('UHID') ? uhid : (pid > 0 ? pid : uhid),
        }),
        _safeGet(
          ApiEndpoints.patientPaymentHistory.replaceAll('{id}', '$pid'),
          queryParameters: {'hospital_id': hospitalId},
        ),
        _safeGet(ApiEndpoints.clinicalOpsLabCases),
        _safeGet(
          ApiEndpoints.getPatientDicomFiles.replaceAll(
            '{id}',
            pid > 0 ? '$pid' : uhid,
          ),
        ),
        _safePost(ApiEndpoints.listPaymentTrans, {
          'patient_id': paymentPatientLookup,
          'hospital_id': hospitalId,
        }),
      ]);

      _appointments = _extractList(detailResults[0]);

      final rawPresc = _extractList(detailResults[1]);
      _prescriptionPaymentGroups = rawPresc;
      final flatPresc = <Map<String, dynamic>>[];
      for (final entry in rawPresc) {
        if (entry['prescription'] is List) {
          final date = (entry['date'] ?? '').toString();
          for (final item in (entry['prescription'] as List).whereType<Map>()) {
            flatPresc.add({
              ...Map<String, dynamic>.from(item),
              if (date.isNotEmpty) 'group_date': date,
            });
          }
        } else {
          flatPresc.add(entry);
        }
      }
      _prescriptions = flatPresc;

      _payments = _extractList(detailResults[2]);
      _treatmentPayments = extractTreatmentPayments(detailResults[5]);

      _labCases = _extractList(detailResults[3]).where((c) {
        final cid = (c['patientId'] ?? '').toString();
        final creg = (c['patientRegNo'] ?? '').toString();
        return (pid > 0 && cid == '$pid') ||
            (uhid.isNotEmpty && (cid == uhid || creg == uhid));
      }).toList();

      // DicomController returns {status: true, files: [...]}, unlike most of
      // the patient APIs which wrap their records in `data`.
      _dicomFiles = _extractDicomList(detailResults[4]);
      if (_dicomFiles.isEmpty && pid > 0 && uhid.isNotEmpty) {
        final altDicom = await _safeGet(
          ApiEndpoints.getPatientDicomFiles.replaceAll('{id}', uhid),
        );
        _dicomFiles = _extractDicomList(altDicom);
      }

      if (pid > 0) {
        final repRes = await _safePost(ApiEndpoints.getPatientMedicalReport, {
          'patient_id': pid,
        });
        _medicalReportsCount = _extractList(repRes).length;
      }
    } catch (_) {
      // Partial tabs still accessible
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _generateAiSummary() async {
    final target = _memberId > 0 ? _memberId : _uhid;
    setState(() => _loadingAi = true);
    try {
      final res = await _api.post(
        ApiEndpoints.generateAiSummary,
        data: {'patient_id': target},
      );
      final body = res.data;
      if (body is Map) {
        final data = body['data'];
        final raw = data is Map
            ? (data['summary'] ?? data['ai_summary'] ?? data['report'])
            : (body['summary'] ?? body['data']);
        final text = stripHtmlSummary(raw?.toString() ?? '');
        if (mounted) {
          setState(
            () => _aiSummary = text.isNotEmpty
                ? text
                : (body['message'] ?? 'No clinical summary generated yet.')
                      .toString(),
          );
        }
      }
    } catch (e) {
      Get.snackbar(
        'AI Summary Error',
        '$e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _loadingAi = false);
    }
  }

  String get _fullName {
    final full =
        '${_profile['first_name'] ?? ''} ${_profile['surname'] ?? _profile['sur_name'] ?? ''}'
            .trim();
    if (full.isNotEmpty) return full;
    return (_profile['name'] ?? _auth.currentUser?.name ?? 'Patient')
        .toString();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      drawer: widget.embedded ? null : const RoleBasedDrawer(),
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            pinned: true,
            leadingWidth: AppLogoDrawerButton.barLeadingWidth,
            titleSpacing: AppLogoDrawerButton.barTitleSpacing,
            leading: widget.embedded
                ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
                : AppLogoDrawerButton.auto(context),
            title: const Text('My Clinical Record'),
            actions: [
              const HospitalThemeAction(),
              IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _loadDetails,
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF145BD9), Color(0xFF0EA5E9)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          child: Text(
                            _fullName.isNotEmpty
                                ? _fullName[0].toUpperCase()
                                : 'P',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _fullName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              if (_uhid.isNotEmpty)
                                Text(
                                  'UHID: $_uhid',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      children: [
                        if ((_profile['phone'] ?? '').toString().isNotEmpty)
                          Text(
                            '📞 ${_profile['phone']}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        if ((_profile['email'] ?? '').toString().isNotEmpty)
                          Text(
                            '✉ ${_profile['email']}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        if ((_profile['age'] ?? '').toString().isNotEmpty ||
                            (_profile['gender'] ?? '').toString().isNotEmpty)
                          Text(
                            '• ${_profile['age'] ?? '-'} yrs, ${_profile['gender'] ?? '-'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: PatientSafetyAlertsBanner(
                patientId: _memberId > 0 ? _memberId : _uhid,
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SliverTabDelegate(
              TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  const Tab(text: 'Overview & AI'),
                  Tab(text: 'Visits (${_appointments.length})'),
                  Tab(text: 'Tooth & Plans (${_treatments.length})'),
                  Tab(text: 'Reports ($_medicalReportsCount)'),
                  Tab(text: 'Prescriptions (${_prescriptions.length})'),
                  Tab(
                    text:
                        'Payments (${_payments.length + _treatmentPayments.length + _prescriptionPaymentGroups.length})',
                  ),
                  Tab(
                    text:
                        'DICOM & Labs (${_dicomFiles.length + _labCases.length})',
                  ),
                  const Tab(text: 'Consents & Notes'),
                  const Tab(text: 'Estimates & EMI'),
                ],
              ),
              scheme.surface,
            ),
          ),
        ],
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildOverviewTab(),
                  _buildVisitsTab(),
                  PatientDiagnosisTreatmentTab(
                    patientId: _memberId,
                    patientName: _fullName,
                    globalPatientId: _uhid,
                    patientAge: int.tryParse('${_profile['age'] ?? ''}'),
                    onDataChanged: _loadDetails,
                  ),
                  MedicalReportsSection(
                    patientId: _memberId,
                    canDelete: false,
                    onCountChanged: (c) {
                      if (mounted && c != _medicalReportsCount) {
                        setState(() => _medicalReportsCount = c);
                      }
                    },
                  ),
                  _buildPrescriptionsTab(),
                  _buildPaymentsTab(),
                  _buildDicomAndLabsTab(),
                  PatientConsentsNotesTab(
                    patientId: _memberId > 0 ? _memberId : _uhid,
                    patientName: _fullName,
                  ),
                  PatientEstimatesInsuranceTab(
                    patientId: _memberId > 0 ? _memberId : _uhid,
                    patientName: _fullName,
                  ),
                ],
              ),
      ),
    );
  }

  List<Map<String, dynamic>> _extractDicomList(dynamic body) {
    final byFiles = _extractList(body, 'files');
    if (byFiles.isNotEmpty) return byFiles;
    final byDicom = _extractList(body, 'dicom_files');
    if (byDicom.isNotEmpty) return byDicom;
    return _extractList(body);
  }

  Widget _buildOverviewTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppTheme.tertiaryColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'AI Clinical Summary',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: _loadingAi ? null : _generateAiSummary,
                      child: Text(_loadingAi ? 'Generating...' : 'Generate'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_aiSummary != null)
                  HospitalFormattedSummary(rawSummary: _aiSummary!)
                else
                  Text(
                    'Tap Generate to view your structured AI diagnosis & treatment summary.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Demographics & Emergency Contact',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => PatientProfileEditSheet.show(
                        context,
                        initialProfile: _profile,
                        onSaved: (updated) {
                          if (mounted) {
                            setState(() => _profile = updated);
                          }
                        },
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _kv('Date of Birth', formatAppointmentDate(_profile['dob'])),
                _kv('Profession', (_profile['profession'] ?? '-').toString()),
                _kv('Address', (_profile['address'] ?? '-').toString()),
                _kv(
                  'Emergency Contact',
                  (_profile['primary_contact_name'] ?? '-').toString(),
                ),
                _kv(
                  'Relationship',
                  (_profile['relationship'] ?? '-').toString(),
                ),
                _kv(
                  'Alt Contact',
                  (_profile['contact_mobile'] ?? '-').toString(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (_treatments.isNotEmpty) ...[
          Text(
            'Treatment Plans (${_treatments.length})',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ..._treatments.take(6).map((t) {
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.medical_services_outlined),
                ),
                title: Text(formatTreatmentSummary(t)),
                subtitle: Text(
                  '${formatDoctorName(t['doctor_name'])} • ${formatAppointmentDate(t['created_at'])}',
                ),
                trailing: HospitalStatusBadge(
                  label: (t['status'] ?? 'Planned').toString(),
                ),
              ),
            );
          }),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  Widget _kv(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value.trim().isEmpty ? '-' : value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisitsTab() {
    if (_appointments.isEmpty) {
      return const HospitalEmptyState(
        icon: Icons.event_busy_outlined,
        title: 'No visits found',
      );
    }
    final sorted = List<Map<String, dynamic>>.from(_appointments)
      ..sort((a, b) {
        final da = formatAppointmentDate(a['appointment_date'] ?? a['date']);
        final db = formatAppointmentDate(b['appointment_date'] ?? b['date']);
        final dateCmp = db.compareTo(da);
        if (dateCmp != 0) return dateCmp;
        final ia = int.tryParse('${a['id'] ?? ''}') ?? 0;
        final ib = int.tryParse('${b['id'] ?? ''}') ?? 0;
        return ib.compareTo(ia);
      });

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: sorted.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final a = sorted[idx];
        final info = extractWebAppointmentInfo(a);
        final statusInfo = formatWebAppointmentStatus(
          a,
          allAppointments: sorted,
        );
        return Card(
          child: ListTile(
            onTap: () => HospitalDetailSheet.show(
              context,
              title: info.diagnosisName,
              subtitle: '${info.aptId} • ${info.doctorName}',
              badge: statusInfo.label,
              icon: Icons.event_rounded,
              fields: [
                HospitalDetailField(
                  label: 'Date & Time',
                  value: info.timeDisplay.isNotEmpty
                      ? '${info.dateDisplay} ${info.timeDisplay}'
                      : info.dateDisplay,
                  icon: Icons.schedule_rounded,
                ),
                HospitalDetailField(
                  label: 'Type / Tooth No.',
                  value: info.typeOrTooth,
                  icon: Icons.medical_services_outlined,
                ),
                if (info.treatmentMethod != '-')
                  HospitalDetailField(
                    label: 'Treatment Method',
                    value: info.treatmentMethod,
                    icon: Icons.healing_outlined,
                  ),
                if (info.totalDisplay != '-')
                  HospitalDetailField(
                    label: 'Total',
                    value: info.totalDisplay,
                    icon: Icons.payments_outlined,
                  ),
                if (statusInfo.subtext != null)
                  HospitalDetailField(
                    label: 'Schedule Note',
                    value: statusInfo.subtext!,
                    icon: Icons.event_repeat_rounded,
                  ),
              ],
            ),
            leading: const CircleAvatar(child: Icon(Icons.event_rounded)),
            title: Text('${info.aptId} • ${info.diagnosisName}'),
            subtitle: Text(
              '${info.dateDisplay}${info.timeDisplay.isNotEmpty ? ' ${info.timeDisplay}' : ''} • ${info.doctorName}'
              '${info.treatmentMethod != '-' ? '\n${info.treatmentMethod}' : ''}',
            ),
            isThreeLine: info.treatmentMethod != '-',
            trailing: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                HospitalStatusBadge(label: statusInfo.label),
                if (statusInfo.subtext != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    statusInfo.subtext!,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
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
        title: 'No prescriptions found',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _prescriptions.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        if (idx == 0) {
          return Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: () => Get.toNamed(AppConstants.loyaltyWalletRoute),
              icon: const Icon(Icons.autorenew_rounded, size: 16),
              label: const Text('Request Refill / Loyalty Wallet'),
            ),
          );
        }
        final p = _prescriptions[idx - 1];
        final paymentRef = p['prescription_payment_id']?.toString();
        final paymentStatus =
            (p['status'] ??
                    (paymentRef != null && paymentRef.isNotEmpty
                        ? 'Recorded'
                        : 'Unpaid'))
                .toString();
        final totalAmount = p['total_amt']?.toString();
        final totalPaid = (p['already_paid'] ?? p['paid_amt'])?.toString();
        final receiptAmount = p['paid_amt']?.toString();
        final schedule = [
          if ('${p['morning'] ?? ''}' == '1') 'Morning',
          if ('${p['afternoon'] ?? ''}' == '1') 'Afternoon',
          if ('${p['evening'] ?? ''}' == '1') 'Evening',
          if ('${p['night'] ?? ''}' == '1') 'Night',
        ].join(', ');
        return Card(
          child: ListTile(
            onTap: () => HospitalDetailSheet.show(
              context,
              title: (p['sub_name'] ?? p['medicine_name'] ?? 'Medicine')
                  .toString(),
              subtitle: 'Prescription details',
              badge: paymentStatus,
              icon: Icons.medication_rounded,
              fields: [
                HospitalDetailField(
                  label: 'Quantity',
                  value: (p['quantity'] ?? '-').toString(),
                  icon: Icons.numbers_rounded,
                ),
                HospitalDetailField(
                  label: 'Dosage Schedule',
                  value: schedule.isNotEmpty ? schedule : 'As directed',
                  icon: Icons.schedule_rounded,
                ),
                if (p['duration'] != null)
                  HospitalDetailField(
                    label: 'Duration',
                    value: p['duration'].toString(),
                    icon: Icons.timelapse_rounded,
                  ),
                HospitalDetailField(
                  label: 'Food Instructions',
                  value: p['after_food'] == true || '${p['after_food']}' == '1'
                      ? 'After food'
                      : p['before_food'] == true || '${p['before_food']}' == '1'
                      ? 'Before food'
                      : 'Not specified',
                  icon: Icons.restaurant_outlined,
                ),
                HospitalDetailField(
                  label: 'Prescribed Date',
                  value: formatAppointmentDate(
                    p['group_date'] ?? p['created_at'],
                  ),
                  icon: Icons.calendar_today_outlined,
                ),
                if (totalAmount != null)
                  HospitalDetailField(
                    label: 'Prescription Amount',
                    value:
                        '${Get.find<AuthController>().currencySymbol}$totalAmount',
                    icon: Icons.payments_outlined,
                  ),
                if (totalPaid != null)
                  HospitalDetailField(
                    label: 'Total Paid',
                    value:
                        '${Get.find<AuthController>().currencySymbol}$totalPaid',
                    icon: Icons.check_circle_outline_rounded,
                  ),
                if (receiptAmount != null && receiptAmount != totalPaid)
                  HospitalDetailField(
                    label: 'This Payment',
                    value:
                        '${Get.find<AuthController>().currencySymbol}$receiptAmount',
                    icon: Icons.receipt_long_outlined,
                  ),
                if (p['balance'] != null)
                  HospitalDetailField(
                    label: 'Balance Due',
                    value:
                        '${Get.find<AuthController>().currencySymbol}${p['balance']}',
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                HospitalDetailField(
                  label: 'Payment Status',
                  value: paymentStatus,
                  icon: Icons.info_outline_rounded,
                ),
                if (paymentRef != null && paymentRef.isNotEmpty)
                  HospitalDetailField(
                    label: 'Payment Reference',
                    value: paymentRef,
                    icon: Icons.tag_rounded,
                  ),
              ],
            ),
            leading: const CircleAvatar(child: Icon(Icons.medication_rounded)),
            title: Text(
              (p['sub_name'] ?? p['medicine_name'] ?? 'Medicine').toString(),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Qty: ${p['quantity'] ?? '-'} • ${formatAppointmentDate(p['group_date'] ?? p['created_at'])}'
              '\n$paymentStatus'
              '${totalAmount != null ? ' • Billed ${Get.find<AuthController>().currencySymbol}$totalAmount' : ''}'
              '${totalPaid != null ? ' • Paid ${Get.find<AuthController>().currencySymbol}$totalPaid' : ''}'
              '${p['balance'] != null ? ' • Due ${Get.find<AuthController>().currencySymbol}${p['balance']}' : ''}',
            ),
            isThreeLine: true,
          ),
        );
      },
    );
  }

  Widget _buildPaymentsTab() {
    final hospitalId =
        int.tryParse('${_profile['hospital_id'] ?? ''}') ??
        _auth.activeHospitalId ??
        1;
    return PatientPaymentsContent(
      treatmentPayments: _treatmentPayments,
      onlineReceipts: _payments,
      prescriptionPaymentGroups: _prescriptionPaymentGroups,
      patientId: _memberId,
      patientName: _fullName,
      patientPhone: _profile['phone']?.toString(),
      patientEmail: _profile['email']?.toString(),
      hospitalId: hospitalId,
      onPaymentSuccess: _loadDetails,
    );
  }

  Widget _buildDicomAndLabsTab() {
    if (_dicomFiles.isEmpty && _labCases.isEmpty) {
      return const HospitalEmptyState(
        icon: Icons.image_search_outlined,
        title: 'No DICOM scans or lab cases yet',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_labCases.isNotEmpty) ...[
          Text(
            'Lab Cases (${_labCases.length})',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ..._labCases.map(
            (c) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: () => HospitalDetailSheet.show(
                  context,
                  title: (c['caseType'] ?? c['labName'] ?? 'Lab Case')
                      .toString(),
                  subtitle: (c['caseCode'] ?? c['caseNumber'] ?? 'Lab Case')
                      .toString(),
                  badge: (c['status'] ?? c['stage'] ?? 'Pending').toString(),
                  icon: Icons.biotech_rounded,
                  fields: [
                    HospitalDetailField(
                      label: 'Case Number',
                      value: (c['caseCode'] ?? c['caseNumber'] ?? '-')
                          .toString(),
                      icon: Icons.tag_rounded,
                    ),
                    HospitalDetailField(
                      label: 'Lab',
                      value: (c['labName'] ?? '-').toString(),
                      icon: Icons.biotech_outlined,
                    ),
                    HospitalDetailField(
                      label: 'Tooth',
                      value: (c['toothNumber'] ?? 'General').toString(),
                      icon: Icons.health_and_safety_outlined,
                    ),
                    HospitalDetailField(
                      label: 'Shade',
                      value: (c['shade'] ?? '-').toString(),
                      icon: Icons.palette_outlined,
                    ),
                    HospitalDetailField(
                      label: 'Sent Date',
                      value: formatAppointmentDate(
                        c['sentDate'] ?? c['sent_date'],
                      ),
                      icon: Icons.outbox_outlined,
                    ),
                    HospitalDetailField(
                      label: 'Due Date',
                      value: formatAppointmentDate(
                        c['dueDate'] ?? c['due_date'],
                      ),
                      icon: Icons.event_available_outlined,
                    ),
                    if (c['doctorName'] != null)
                      HospitalDetailField(
                        label: 'Doctor',
                        value: 'Dr. ${c['doctorName']}',
                        icon: Icons.person_outline_rounded,
                      ),
                    HospitalDetailField(
                      label: 'Status',
                      value: (c['status'] ?? c['stage'] ?? 'Pending')
                          .toString(),
                      icon: Icons.info_outline_rounded,
                    ),
                    HospitalDetailField(
                      label: 'Notes',
                      value: (c['notes'] ?? 'No notes').toString(),
                      icon: Icons.notes_rounded,
                    ),
                  ],
                ),
                leading: const CircleAvatar(child: Icon(Icons.biotech_rounded)),
                title: Text(
                  (c['caseType'] ?? c['labName'] ?? 'Lab Case').toString(),
                ),
                subtitle: Text((c['notes'] ?? c['createdAt'] ?? '').toString()),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.view_in_ar_rounded),
                      tooltip: '3D Scans & Timeline',
                      onPressed: () => LabCaseAttachmentsSheet.showAttachments(
                        context,
                        labCase: c,
                        readOnly: true,
                      ),
                    ),
                    HospitalStatusBadge(
                      label: (c['status'] ?? c['stage'] ?? 'Pending')
                          .toString(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (_dicomFiles.isNotEmpty) ...[
          Text(
            'DICOM Radiographs (${_dicomFiles.length})',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ..._dicomFiles.map(
            (f) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: () => DicomViewerSheet.show(context, {
                  if (_profile['hospital_id'] != null)
                    'hospital_id': _profile['hospital_id'],
                  if (_profile['business_id'] != null)
                    'business_id': _profile['business_id'],
                  ...f,
                }),
                leading: const CircleAvatar(
                  child: Icon(Icons.medical_services_rounded),
                ),
                title: Text(
                  (f['filename'] ??
                          f['file_name'] ??
                          f['study_description'] ??
                          'DICOM Study')
                      .toString(),
                ),
                subtitle: Text(
                  '${f['modality'] ?? 'Dental'} • ${formatAppointmentDate(f['study_date'] ?? f['created_at'])}',
                ),
                trailing: const Icon(Icons.visibility_rounded),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SliverTabDelegate extends SliverPersistentHeaderDelegate {
  _SliverTabDelegate(this.tabBar, this.bgColor);
  final TabBar tabBar;
  final Color bgColor;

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
    return ColoredBox(color: bgColor, child: tabBar);
  }

  @override
  bool shouldRebuild(covariant _SliverTabDelegate oldDelegate) => true;
}
