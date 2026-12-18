import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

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
    final isDark = theme.brightness == Brightness.dark;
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
            actions: [
              AppBarActionButton(
                tooltip: 'Refresh',
                icon: Icons.refresh_rounded,
                onPressed: () {
                  HapticUtils.light();
                  _loadDetails();
                },
              ),
              const SizedBox(width: 12),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: pureDark
                        ? const [Color(0xFF0E1B33), Color(0xFF132C59)]
                        : isDark
                        ? const [
                            Color(0xFF0F2D6B),
                            Color(0xFF145BD9),
                            Color(0xFF0284C7),
                          ]
                        : const [Color(0xFF145BD9), Color(0xFF0EA5E9)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: pureDark
                      ? Border.all(
                          color: scheme.primary.withValues(alpha: 0.35),
                        )
                      : null,
                  boxShadow: isDark
                      ? null
                      : [
                          BoxShadow(
                            color: const Color(0xFF145BD9)
                                .withValues(alpha: 0.22),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -24,
                        top: -24,
                        child: Container(
                          width: 112,
                          height: 112,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.2),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.4,
                                      ),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      _fullName.isNotEmpty
                                          ? _fullName[0].toUpperCase()
                                          : 'P',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 20,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 17.5,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      if (_uhid.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.16,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            'UHID: $_uhid',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if ((_profile['phone'] ?? '')
                                    .toString()
                                    .isNotEmpty ||
                                (_profile['email'] ?? '')
                                    .toString()
                                    .isNotEmpty ||
                                (_profile['age'] ?? '').toString().isNotEmpty ||
                                (_profile['gender'] ?? '')
                                    .toString()
                                    .isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if ((_profile['phone'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    _HeroPill(
                                      icon: Icons.phone_outlined,
                                      text: '${_profile['phone']}',
                                    ),
                                  if ((_profile['email'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    _HeroPill(
                                      icon: Icons.mail_outline_rounded,
                                      text: '${_profile['email']}',
                                    ),
                                  if ((_profile['age'] ?? '')
                                          .toString()
                                          .isNotEmpty ||
                                      (_profile['gender'] ?? '')
                                          .toString()
                                          .isNotEmpty)
                                    _HeroPill(
                                      icon: Icons.person_outline_rounded,
                                      text:
                                          '${_profile['age'] ?? '-'} yrs, ${_profile['gender'] ?? '-'}',
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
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

  Widget _buildOverviewTab() {
    final scheme = Theme.of(context).colorScheme;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppTheme.tertiaryColor.withValues(alpha: 0.28),
            ),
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
                      color: AppTheme.tertiaryColor.withValues(
                        alpha: pureDark ? 0.22 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppTheme.tertiaryColor,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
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
              const SizedBox(height: 12),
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
        const SizedBox(height: 14),
        () {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final mutedSurface = pureDark
              ? AppTheme.pureDarkContainerHigh
              : scheme.surfaceContainerHighest.withValues(
                  alpha: isDark ? 0.5 : 0.45,
                );
          String cleanVal(dynamic v) {
            final s = (v ?? '').toString().trim();
            return (s.isEmpty || s == 'null' || s == '-') ? '-' : s;
          }

          final dob = cleanVal(formatAppointmentDate(_profile['dob']));
          final profession = cleanVal(_profile['profession']);
          final address = cleanVal(_profile['address']);
          final emergencyName = cleanVal(_profile['primary_contact_name']);
          final relationship = cleanVal(_profile['relationship']);
          final altContact = cleanVal(_profile['contact_mobile']);
          final hasEmergency = emergencyName != '-' || altContact != '-';

          return Container(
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
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(
                          alpha: pureDark ? 0.22 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(10),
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
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Personal profile & emergency contact',
                            style: Theme.of(context).textTheme.bodySmall,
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
                _kv('Date of Birth', dob == '-' ? 'Not added' : dob),
                _kv(
                  'Profession',
                  profession == '-' ? 'Not added' : profession,
                ),
                _kv(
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
                          const Icon(
                            Icons.emergency_outlined,
                            size: 16,
                            color: AppTheme.warningColor,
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
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: altContact == '-'
                                ? FontWeight.w400
                                : FontWeight.w600,
                          ),
                        ),
                      ] else
                        Text(
                          'No emergency contact added yet. Tap Edit to add.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }(),
        const SizedBox(height: 16),
        if (_treatments.isNotEmpty) ...[
          HospitalSectionHeader(
            title: 'Treatment Plans (${_treatments.length})',
            subtitle: 'Recent dental treatment plans and status',
          ),
          const SizedBox(height: 10),
          ..._treatments.take(6).map((t) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(
                      alpha: pureDark ? 0.22 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.medical_services_outlined,
                    color: scheme.primary,
                    size: 19,
                  ),
                ),
                title: Text(
                  formatTreatmentSummary(t),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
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

    final scheme = Theme.of(context).colorScheme;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: sorted.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final a = sorted[idx];
        final info = extractWebAppointmentInfo(a);
        final statusInfo = formatWebAppointmentStatus(
          a,
          allAppointments: sorted,
        );
        return Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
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
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: pureDark ? 0.22 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.event_rounded,
                      color: scheme.primary,
                      size: 20,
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
                                '${info.aptId} • ${info.diagnosisName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            HospitalStatusBadge(label: statusInfo.label),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${info.dateDisplay}${info.timeDisplay.isNotEmpty ? ' ${info.timeDisplay}' : ''} • ${info.doctorName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (info.treatmentMethod != '-' ||
                            statusInfo.subtext != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            statusInfo.subtext ?? info.treatmentMethod,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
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
        title: 'No prescriptions found',
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: _prescriptions.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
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
        final slots = <String>[
          if ('${p['morning'] ?? ''}' == '1') 'Morning',
          if ('${p['afternoon'] ?? ''}' == '1') 'Afternoon',
          if ('${p['evening'] ?? ''}' == '1') 'Evening',
          if ('${p['night'] ?? ''}' == '1') 'Night',
        ];
        final schedule = slots.join(', ');
        return Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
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
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppTheme.tealAccent.withValues(
                        alpha: pureDark ? 0.22 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.medication_rounded,
                      color: AppTheme.tealAccent,
                      size: 20,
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
                                (p['sub_name'] ??
                                        p['medicine_name'] ??
                                        'Medicine')
                                    .toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            HospitalStatusBadge(label: paymentStatus),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Qty: ${p['quantity'] ?? '-'} • ${formatAppointmentDate(p['group_date'] ?? p['created_at'])}'
                          '${totalAmount != null ? ' • Billed ${Get.find<AuthController>().currencySymbol}$totalAmount' : ''}'
                          '${totalPaid != null ? ' • Paid ${Get.find<AuthController>().currencySymbol}$totalPaid' : ''}'
                          '${p['balance'] != null ? ' • Due ${Get.find<AuthController>().currencySymbol}${p['balance']}' : ''}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (slots.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: slots
                                .map(
                                  (slot) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.primary.withValues(
                                        alpha: pureDark ? 0.2 : 0.08,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      slot,
                                      style: TextStyle(
                                        color: scheme.primary,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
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
        subtitle:
            'Radiographs, 3D intraoral scans, and dental lab cases will appear here.',
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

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
            final sub = (c['notes'] ?? c['createdAt'] ?? '').toString().trim();

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => HospitalDetailSheet.show(
                    context,
                    title: title,
                    subtitle: (c['caseCode'] ?? c['caseNumber'] ?? 'Lab Case')
                        .toString(),
                    badge: status,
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
                        value: status,
                        icon: Icons.info_outline_rounded,
                      ),
                      HospitalDetailField(
                        label: 'Notes',
                        value: (c['notes'] ?? 'No notes').toString(),
                        icon: Icons.notes_rounded,
                      ),
                    ],
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppTheme.tertiaryColor.withValues(
                              alpha: pureDark ? 0.22 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.biotech_rounded,
                            color: AppTheme.tertiaryColor,
                            size: 20,
                          ),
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
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (sub.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  sub,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.view_in_ar_rounded, size: 20),
                          tooltip: '3D Scans & Timeline',
                          onPressed: () =>
                              LabCaseAttachmentsSheet.showAttachments(
                                context,
                                labCase: c,
                                readOnly: true,
                              ),
                        ),
                        HospitalStatusBadge(label: status),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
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
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => DicomViewerSheet.show(context, {
                    if (_profile['hospital_id'] != null)
                      'hospital_id': _profile['hospital_id'],
                    if (_profile['business_id'] != null)
                      'business_id': _profile['business_id'],
                    ...f,
                  }),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(
                              alpha: pureDark ? 0.22 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            Icons.medical_services_rounded,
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
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${f['modality'] ?? 'Dental'} • ${formatAppointmentDate(f['study_date'] ?? f['created_at'])}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.visibility_rounded,
                          size: 20,
                          color: scheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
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
