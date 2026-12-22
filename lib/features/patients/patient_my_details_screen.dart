import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../../core/utils/treatment_formatter.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../dicom/presentation/widgets/dicom_viewer_sheet.dart';
import '../phase2/presentation/widgets/lab_case_attachments_sheet.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/medical_reports_section.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../shared/widgets/theme_aware_app_bar.dart';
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
    this.reloadToken = 0,
    this.onOpenDrawer,
  });

  final int initialTabIndex;
  final bool embedded;
  final int reloadToken;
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
  void didUpdateWidget(covariant PatientMyDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reloadToken != widget.reloadToken) {
      _loadDetails();
    }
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

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: widget.embedded ? null : RoleBasedDrawer.forScreen(context),
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            pinned: true,
            elevation: 0,
            scrolledUnderElevation: 1,
            surfaceTintColor: Colors.transparent,
            backgroundColor: cardColor,
            leadingWidth: AppLogoDrawerButton.barLeadingWidth,
            titleSpacing: AppLogoDrawerButton.barTitleSpacing,
            leading: widget.embedded
                ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
                : AppLogoDrawerButton.auto(context),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'My Clinical Record',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurface,
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                if (_uhid.isNotEmpty)
                  Text(
                    'UHID: $_uhid',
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
            actions: widget.embedded
                ? const [
                    AppBarNotificationButton(),
                    // Preserved Refresh action for reuse:
                    // AppBarActionButton(
                    //   tooltip: 'Refresh',
                    //   icon: Icons.refresh_rounded,
                    //   onPressed: () {
                    //     HapticUtils.light();
                    //     _loadDetails();
                    //   },
                    // ),
                    SizedBox(width: 12),
                  ]
                : null,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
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
                indicatorSize: TabBarIndicatorSize.label,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w500,
                ),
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
              cardColor,
              borderColor.withValues(alpha: 0.65),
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

  ({String day, String month})? _parseRecordDayMonth(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty || clean == '-') return null;
    var parsed = DateTime.tryParse(clean);
    if (parsed == null && clean.contains(' ')) {
      parsed = DateTime.tryParse(clean.split(' ').first);
    }
    if (parsed == null) {
      for (final pattern in const [
        'dd MMM yyyy',
        'd MMM yyyy',
        'dd-MM-yyyy',
        'dd/MM/yyyy',
        'yyyy/MM/dd',
      ]) {
        try {
          parsed = DateFormat(pattern).parseStrict(clean);
          break;
        } catch (_) {}
      }
    }
    if (parsed == null) return null;
    return (
      day: DateFormat('dd').format(parsed),
      month: DateFormat('MMM').format(parsed).toUpperCase(),
    );
  }

  Widget _buildOverviewTab() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final mutedSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.5 : 0.45);

    String cleanVal(dynamic v) {
      final s = (v ?? '').toString().trim();
      return (s.isEmpty || s == 'null' || s == '-') ? '-' : s;
    }

    final phone = cleanVal(_profile['phone']);
    final email = cleanVal(_profile['email']);
    final age = cleanVal(_profile['age']);
    final gender = cleanVal(_profile['gender']);
    final dob = cleanVal(formatAppointmentDate(_profile['dob']));
    final profession = cleanVal(_profile['profession']);
    final address = cleanVal(_profile['address']);
    final emergencyName = cleanVal(_profile['primary_contact_name']);
    final relationship = cleanVal(_profile['relationship']);
    final altContact = cleanVal(_profile['contact_mobile']);
    final hasEmergency = emergencyName != '-' || altContact != '-';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        // Quick Record Section Jump Tiles
        Row(
          children: [
            Expanded(
              child: _RecordShortcutTile(
                label: 'Visits',
                count: '${_appointments.length}',
                icon: Icons.event_note_rounded,
                cardColor: cardColor,
                borderColor: borderColor,
                pureDark: pureDark,
                onTap: () => _tabController.animateTo(1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _RecordShortcutTile(
                label: 'Plans',
                count: '${_treatments.length}',
                icon: Icons.medical_information_outlined,
                cardColor: cardColor,
                borderColor: borderColor,
                pureDark: pureDark,
                onTap: () => _tabController.animateTo(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _RecordShortcutTile(
                label: 'Reports',
                count: '$_medicalReportsCount',
                icon: Icons.folder_copy_outlined,
                cardColor: cardColor,
                borderColor: borderColor,
                pureDark: pureDark,
                onTap: () => _tabController.animateTo(3),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _RecordShortcutTile(
                label: 'Rx',
                count: '${_prescriptions.length}',
                icon: Icons.medication_outlined,
                cardColor: cardColor,
                borderColor: borderColor,
                pureDark: pureDark,
                onTap: () => _tabController.animateTo(4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // AI Clinical Summary Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppTheme.tertiaryColor.withValues(
                        alpha: pureDark ? 0.2 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppTheme.tertiaryColor,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Clinical Summary',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Synthesized diagnosis & care overview',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _loadingAi ? null : _generateAiSummary,
                    child: Text(_loadingAi ? 'Generating...' : 'Generate'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_loadingAi)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(minHeight: 3),
                )
              else if (_aiSummary != null)
                HospitalFormattedSummary(rawSummary: _aiSummary!)
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: mutedSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Tap Generate to view your structured AI diagnosis & treatment summary.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Demographics & Emergency Contact Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: pureDark ? 0.2 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.badge_outlined,
                      color: scheme.primary,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Demographics & Emergency Contact',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Personal profile & emergency contact',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      HapticUtils.light();
                      PatientProfileEditSheet.show(
                        context,
                        initialProfile: _profile,
                        onSaved: (updated) {
                          if (mounted) {
                            setState(() => _profile = updated);
                          }
                        },
                      );
                    },
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text(
                      'Edit',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              Divider(height: 22, color: borderColor.withValues(alpha: 0.7)),
              if (phone != '-') _kvIcon(Icons.phone_outlined, 'Mobile', phone),
              if (email != '-')
                _kvIcon(Icons.mail_outline_rounded, 'Email', email),
              if (age != '-' || gender != '-')
                _kvIcon(
                  Icons.person_outline_rounded,
                  'Age & Gender',
                  '${age == '-' ? '-' : '$age yrs'} • $gender',
                ),
              _kvIcon(
                Icons.cake_outlined,
                'Date of Birth',
                dob == '-' ? 'Not added' : dob,
              ),
              _kvIcon(
                Icons.work_outline_rounded,
                'Profession',
                profession == '-' ? 'Not added' : profession,
              ),
              _kvIcon(
                Icons.home_outlined,
                'Address',
                address == '-' ? 'Not added' : address,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: mutedSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.emergency_outlined,
                          size: 16,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'EMERGENCY CONTACT',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (relationship != '-')
                          HospitalStatusBadge(
                            label: relationship,
                            color: scheme.primary,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (hasEmergency) ...[
                      Text(
                        emergencyName == '-'
                            ? 'Contact name not added'
                            : emergencyName,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: emergencyName == '-'
                              ? FontWeight.w400
                              : FontWeight.w700,
                          color: emergencyName == '-'
                              ? scheme.onSurfaceVariant
                              : scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        altContact == '-'
                            ? 'Alternate mobile not added'
                            : altContact,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: altContact == '-'
                              ? FontWeight.w400
                              : FontWeight.w600,
                          color: altContact == '-'
                              ? scheme.onSurfaceVariant
                              : scheme.onSurface,
                        ),
                      ),
                    ] else
                      Text(
                        'No emergency contact added yet. Tap Edit to add.',
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_treatments.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: HospitalSectionHeader(
                  title: 'Treatment Plans (${_treatments.length})',
                  subtitle: 'Recent dental treatment plans and status',
                ),
              ),
              TextButton(
                onPressed: () => _tabController.animateTo(2),
                child: const Text('View All'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._treatments.take(6).map((t) {
            final status = (t['status'] ?? 'Planned').toString();
            final rawDate = (t['created_at'] ?? '').toString();
            return _ClinicalRecordCard(
              dateParts: _parseRecordDayMonth(rawDate),
              fallbackIcon: Icons.medical_services_outlined,
              status: status,
              tag: 'Plan',
              title: formatTreatmentSummary(t),
              subtitle: formatDoctorName(t['doctor_name']),
              onTap: () => _tabController.animateTo(2),
            );
          }),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  Widget _kvIcon(IconData icon, String label, String value) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 15, color: scheme.primary),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.trim().isEmpty ? '-' : value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        HospitalSectionHeader(
          title: 'Visit History (${sorted.length})',
          subtitle: 'Tap any visit for full clinical notes & fee details',
        ),
        const SizedBox(height: 10),
        ...sorted.map((a) {
          final info = extractWebAppointmentInfo(a);
          final statusInfo = formatWebAppointmentStatus(
            a,
            allAppointments: sorted,
          );
          final rawDate = (a['appointment_date'] ?? a['date'] ?? '').toString();
          final subtitleParts = <String>[
            if (info.timeDisplay.isNotEmpty) info.timeDisplay,
            info.doctorName,
          ];
          return _ClinicalRecordCard(
            dateParts: _parseRecordDayMonth(rawDate),
            fallbackIcon: Icons.event_rounded,
            status: statusInfo.label,
            tag: info.aptId,
            title: info.diagnosisName,
            subtitle: subtitleParts.join(' • '),
            footnote: statusInfo.subtext,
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
          );
        }),
      ],
    );
  }

  Widget _buildPrescriptionsTab() {
    if (_prescriptions.isEmpty) {
      return const HospitalEmptyState(
        icon: Icons.medication_outlined,
        title: 'No prescriptions found',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Row(
          children: [
            Expanded(
              child: HospitalSectionHeader(
                title: 'Prescriptions (${_prescriptions.length})',
                subtitle: 'Tap a medication for dosage schedule & bill details',
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Get.toNamed(
                AppConstants.loyaltyWalletRoute,
                arguments: const {'tabIndex': 1},
              ),
              icon: const Icon(Icons.autorenew_rounded, size: 15),
              label: const Text('Refill'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ..._prescriptions.map((p) {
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
          final slots = <String>[
            if ('${p['morning'] ?? ''}' == '1') 'Morning',
            if ('${p['afternoon'] ?? ''}' == '1') 'Afternoon',
            if ('${p['evening'] ?? ''}' == '1') 'Evening',
            if ('${p['night'] ?? ''}' == '1') 'Night',
          ];
          final schedule = slots.join(', ');
          final rawDate = (p['group_date'] ?? p['created_at'] ?? '').toString();
          final medicine = (p['sub_name'] ?? p['medicine_name'] ?? 'Medicine')
              .toString();
          final qty = (p['quantity'] ?? '-').toString();

          return _ClinicalRecordCard(
            dateParts: _parseRecordDayMonth(rawDate),
            fallbackIcon: Icons.medication_rounded,
            status: paymentStatus,
            tag: slots.isNotEmpty ? '${slots.length}x daily' : 'Rx',
            title: medicine,
            subtitle: 'Qty: $qty',
            onTap: () => HospitalDetailSheet.show(
              context,
              title: medicine,
              subtitle: 'Prescription details',
              badge: paymentStatus,
              icon: Icons.medication_rounded,
              fields: [
                HospitalDetailField(
                  label: 'Quantity',
                  value: qty,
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
                  value: formatAppointmentDate(rawDate),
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
          );
        }),
      ],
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
        subtitle: 'Radiographs, 3D intraoral scans, and dental lab cases will appear here.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (_labCases.isNotEmpty) ...[
          HospitalSectionHeader(
            title: 'Lab Cases (${_labCases.length})',
            subtitle: 'Crowns, prosthetics & 3D lab attachments',
          ),
          const SizedBox(height: 10),
          ..._labCases.map((c) {
            final status = (c['status'] ?? c['stage'] ?? 'Pending').toString();
            final title = (c['caseType'] ?? c['labName'] ?? 'Lab Case')
                .toString();
            final caseCode = (c['caseCode'] ?? c['caseNumber'] ?? 'Lab Case')
                .toString();
            final labName = (c['labName'] ?? '').toString().trim();
            final tooth = (c['toothNumber'] ?? '').toString().trim();
            final rawDate =
                (c['sentDate'] ?? c['sent_date'] ?? c['createdAt'] ?? '')
                    .toString();
            final subParts = <String>[
              if (labName.isNotEmpty) labName,
              if (tooth.isNotEmpty) 'Tooth #$tooth',
            ];

            return _ClinicalRecordCard(
              dateParts: _parseRecordDayMonth(rawDate),
              fallbackIcon: Icons.biotech_rounded,
              status: status,
              tag: caseCode,
              title: title,
              subtitle: subParts.isNotEmpty
                  ? subParts.join(' • ')
                  : 'Tap to inspect case details',
              trailingWidget: IconButton(
                icon: const Icon(Icons.view_in_ar_rounded, size: 19),
                tooltip: '3D Scans & Timeline',
                onPressed: () => LabCaseAttachmentsSheet.showAttachments(
                  context,
                  labCase: c,
                  readOnly: true,
                ),
              ),
              onTap: () => HospitalDetailSheet.show(
                context,
                title: title,
                subtitle: caseCode,
                badge: status,
                icon: Icons.biotech_rounded,
                fields: [
                  HospitalDetailField(
                    label: 'Case Number',
                    value: (c['caseCode'] ?? c['caseNumber'] ?? '-').toString(),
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
                    value: formatAppointmentDate(c['dueDate'] ?? c['due_date']),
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
                    value: status,
                    icon: Icons.info_outline_rounded,
                  ),
                  HospitalDetailField(
                    label: 'Notes',
                    value: (c['notes'] ?? 'No notes').toString(),
                    icon: Icons.notes_rounded,
                  ),
                ],
                actions: [
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      LabCaseAttachmentsSheet.showAttachments(
                        context,
                        labCase: c,
                        readOnly: true,
                      );
                    },
                    icon: const Icon(Icons.view_in_ar_rounded, size: 18),
                    label: const Text('3D Scans & Timeline'),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 14),
        ],
        if (_dicomFiles.isNotEmpty) ...[
          HospitalSectionHeader(
            title: 'DICOM Radiographs (${_dicomFiles.length})',
            subtitle: 'Tap to inspect dental X-rays and CBCT scans',
          ),
          const SizedBox(height: 10),
          ..._dicomFiles.map((f) {
            final title =
                (f['filename'] ??
                        f['file_name'] ??
                        f['study_description'] ??
                        'DICOM Study')
                    .toString();
            final modality = (f['modality'] ?? 'Dental').toString();
            final rawDate = (f['study_date'] ?? f['created_at'] ?? '')
                .toString();
            final displayDate = formatAppointmentDate(rawDate);

            return _ClinicalRecordCard(
              dateParts: _parseRecordDayMonth(rawDate),
              fallbackIcon: Icons.medical_services_rounded,
              status: modality,
              tag: 'DICOM',
              title: title,
              subtitle: displayDate != '-' && displayDate.isNotEmpty
                  ? 'Captured $displayDate'
                  : 'Tap to open viewer',
              onTap: () => DicomViewerSheet.show(context, {
                if (_profile['hospital_id'] != null)
                  'hospital_id': _profile['hospital_id'],
                if (_profile['business_id'] != null)
                  'business_id': _profile['business_id'],
                ...f,
              }),
            );
          }),
        ],
      ],
    );
  }
}

class _RecordShortcutTile extends StatelessWidget {
  const _RecordShortcutTile({
    required this.label,
    required this.count,
    required this.icon,
    required this.cardColor,
    required this.borderColor,
    required this.pureDark,
    required this.onTap,
  });

  final String label;
  final String count;
  final IconData icon;
  final Color cardColor;
  final Color borderColor;
  final bool pureDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticUtils.selection();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(
                    alpha: pureDark ? 0.16 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon, size: 13, color: scheme.primary),
              ),
              const SizedBox(height: 6),
              Text(
                count,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClinicalRecordCard extends StatelessWidget {
  const _ClinicalRecordCard({
    required this.dateParts,
    required this.fallbackIcon,
    required this.status,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.footnote,
    this.trailingWidget,
  });

  final ({String day, String month})? dateParts;
  final IconData fallbackIcon;
  final String status;
  final String tag;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? footnote;
  final Widget? trailingWidget;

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
    final dateBoxSurface = scheme.primary.withValues(
      alpha: pureDark ? 0.16 : 0.08,
    );
    final chevronBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.45 : 0.55,
          );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 54,
                  decoration: BoxDecoration(
                    color: dateBoxSurface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: dateParts != null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              dateParts!.day,
                              style: TextStyle(
                                color: scheme.primary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              dateParts!.month,
                              style: TextStyle(
                                color: scheme.primary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        )
                      : Icon(fallbackIcon, size: 20, color: scheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          HospitalStatusBadge(label: status),
                          if (tag.isNotEmpty && tag != '-') ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                tag,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (footnote != null && footnote!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          footnote!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailingWidget != null) ...[
                  const SizedBox(width: 4),
                  trailingWidget!,
                ],
                const SizedBox(width: 8),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: chevronBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SliverTabDelegate extends SliverPersistentHeaderDelegate {
  _SliverTabDelegate(this.tabBar, this.bgColor, this.borderColor);
  final TabBar tabBar;
  final Color bgColor;
  final Color borderColor;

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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(bottom: BorderSide(color: borderColor, width: 0.8)),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _SliverTabDelegate oldDelegate) => true;
}
