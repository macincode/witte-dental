import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class SpecialtyVitalsScreen extends StatefulWidget {
  const SpecialtyVitalsScreen({
    super.key,
    this.patientId,
    this.embedded = false,
  });

  final dynamic patientId;
  final bool embedded;

  @override
  State<SpecialtyVitalsScreen> createState() => _SpecialtyVitalsScreenState();
}

class _SpecialtyVitalsScreenState extends State<SpecialtyVitalsScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  late TabController _tabController;

  bool _loading = true;
  String _vitalsSearch = '';
  String _vitalsFilter = 'All';
  String _flowsheetSearch = '';
  String _flowsheetFilter = 'All';
  List<Map<String, dynamic>> _vitals = [];
  List<Map<String, dynamic>> _flowsheets = [];
  List<Map<String, dynamic>> _patients = [];
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_loadData());
    });
    _loadData();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    _tabController.dispose();
    super.dispose();
  }

  bool _isPureDark(BuildContext context) {
    return (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final qp = widget.patientId != null
          ? {'patient_id': widget.patientId}
          : null;
      final res = await Future.wait([
        _api.get(
          '${ApiEndpoints.specialtyClinical}/vitals',
          queryParameters: qp,
        ),
        _api.get(
          '${ApiEndpoints.specialtyClinical}/flowsheets',
          queryParameters: qp,
        ),
      ]);
      if (res[0].data is Map && res[0].data['data'] is Map) {
        final d = res[0].data['data'] as Map;
        _vitals = ((d['logs'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        if (d['patients'] is List && _patients.isEmpty) {
          _patients = (d['patients'] as List)
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        }
      }
      if (res[1].data is Map && res[1].data['data'] is Map) {
        final d = res[1].data['data'] as Map;
        _flowsheets = ((d['records'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Specialty & Vitals',
          'Unable to load chairside vitals or specialty sheets.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openVitalsSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LogVitalsSheet(
        api: _api,
        fixedPatientId: widget.patientId,
        patients: _patients,
      ),
    );
    if (saved == true && mounted) unawaited(_loadData());
  }

  List<Map<String, dynamic>> get _filteredVitals {
    final q = _vitalsSearch.trim().toLowerCase();
    return _vitals.where((v) {
      final alert = (v['safety_alert'] ?? '').toString().trim();
      final asa = (v['asa_grade'] ?? 'I').toString().toUpperCase();
      if (_vitalsFilter == 'Alerts' && alert.isEmpty) return false;
      if (_vitalsFilter == 'ASA III–IV' && asa != 'III' && asa != 'IV') {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${v['patient_name'] ?? ''} asa $asa ${v['la_drug'] ?? ''} $alert'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  List<Map<String, dynamic>> get _filteredFlowsheets {
    final q = _flowsheetSearch.trim().toLowerCase();
    return _flowsheets.where((f) {
      final type = (f['specialty_type'] ?? '').toString().toLowerCase();
      if (_flowsheetFilter != 'All' &&
          !type.contains(_flowsheetFilter.toLowerCase())) {
        return false;
      }
      if (q.isNotEmpty) {
        final cd = (f['clinical_data'] is Map)
            ? f['clinical_data'] as Map
            : const {};
        final hay =
            '${f['title'] ?? ''} ${f['patient_name'] ?? ''} $type ${f['tooth_number'] ?? ''} ${cd['primary_metric'] ?? ''} ${cd['notes_udi'] ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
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
    final chevronBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.45 : 0.55,
          );

    final tabBar = TabBar(
      controller: _tabController,
      indicatorSize: TabBarIndicatorSize.label,
      labelStyle: const TextStyle(fontWeight: FontWeight.w700),
      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
      tabs: const [
        Tab(text: 'Vitals & LA Safety'),
        Tab(text: 'Endo / Ortho / Implant'),
      ],
    );

    final bodyContent = _loading
        ? const Center(child: CircularProgressIndicator())
        : TabBarView(
            controller: _tabController,
            children: [
              _buildVitalsTab(
                context,
                pureDark: pureDark,
                cardColor: cardColor,
                borderColor: borderColor,
                chevronBg: chevronBg,
              ),
              _buildFlowsheetsTab(
                context,
                pureDark: pureDark,
                cardColor: cardColor,
                borderColor: borderColor,
                chevronBg: chevronBg,
              ),
            ],
          );

    if (widget.embedded) {
      return Stack(
        children: [
          Column(
            children: [
              Material(
                color: cardColor,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    tabBar,
                    Divider(height: 1, thickness: 0.8, color: borderColor),
                  ],
                ),
              ),
              Expanded(child: bodyContent),
            ],
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              heroTag: 'embedded_vitals_fab',
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () {
                HapticUtils.medium();
                _openVitalsSheet();
              },
              icon: const Icon(Icons.monitor_heart_rounded),
              label: const Text(
                'Log Vitals / LA',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: widget.patientId == null
          ? RoleBasedDrawer.forScreen(context)
          : null,
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: widget.patientId == null
            ? AppLogoDrawerButton.barLeadingWidth
            : null,
        titleSpacing: widget.patientId == null
            ? AppLogoDrawerButton.barTitleSpacing
            : null,
        leading: widget.patientId == null
            ? AppLogoDrawerButton.auto(context)
            : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Vitals & Specialty Sheets',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Chairside LA safety & UDI flowsheets',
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
        // Preserved Refresh action for reuse (with theme_aware_app_bar import):
        // actions: [
        //   AppBarActionButton(
        //     icon: Icons.refresh_rounded,
        //     tooltip: 'Refresh',
        //     onPressed: () {
        //       HapticUtils.light();
        //       _loadData();
        //     },
        //   ),
        //   const SizedBox(width: 12),
        // ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight + 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              tabBar,
              Divider(
                height: 1,
                thickness: 0.8,
                color: borderColor.withValues(alpha: 0.65),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          HapticUtils.medium();
          _openVitalsSheet();
        },
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.monitor_heart_rounded),
        label: const Text(
          'Log Vitals / LA',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: bodyContent,
    );
  }

  Widget _buildVitalsTab(
    BuildContext context, {
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
    required Color chevronBg,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final alertCount = _vitals
        .where((v) => (v['safety_alert'] ?? '').toString().trim().isNotEmpty)
        .length;
    final clearedCount = _vitals.length - alertCount;
    final visible = _filteredVitals;

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          _VitalsKpiRow(
            items: [
              ('Logged', _vitals.length, scheme.primary),
              ('Cleared', clearedCount, AppTheme.tealAccent),
              ('Alerts', alertCount, AppTheme.errorColor),
            ],
            cardColor: cardColor,
            borderColor: borderColor,
          ),
          const SizedBox(height: 12),
          HospitalSearchField(
            hintText: 'Search patient, ASA grade, anesthetic, or alert...',
            onChanged: (v) => setState(() => _vitalsSearch = v),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in const ['All', 'Alerts', 'ASA III–IV'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f),
                      selected: _vitalsFilter == f,
                      showCheckmark: false,
                      backgroundColor: cardColor,
                      selectedColor: scheme.primary.withValues(alpha: 0.16),
                      side: BorderSide(
                        color: _vitalsFilter == f
                            ? scheme.primary
                            : borderColor,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: _vitalsFilter == f
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: _vitalsFilter == f
                            ? scheme.primary
                            : scheme.onSurface,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      onSelected: (_) {
                        HapticUtils.selection();
                        setState(() => _vitalsFilter = f);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (visible.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 30),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: HospitalEmptyState(
                icon: Icons.monitor_heart_outlined,
                title: _vitals.isEmpty
                    ? 'No chairside vitals or LA logs recorded'
                    : 'No matching vitals records',
                subtitle: _vitals.isEmpty
                    ? 'Tap Log Vitals / LA to record pre-op blood pressure, SpO2, and anesthetic dose.'
                    : 'Try clearing your search or switching the safety filter.',
              ),
            )
          else ...[
            HospitalSectionHeader(
              title: 'Chairside Safety Logs (${visible.length})',
              subtitle: 'Tap any log to view anesthetic dose & ASA status',
            ),
            const SizedBox(height: 10),
            for (final v in visible)
              _buildVitalCard(
                context,
                v: v,
                pureDark: pureDark,
                cardColor: cardColor,
                borderColor: borderColor,
                chevronBg: chevronBg,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildVitalCard(
    BuildContext context, {
    required Map<String, dynamic> v,
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
    required Color chevronBg,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final alert = (v['safety_alert'] ?? '').toString().trim();
    final hasAlert = alert.isNotEmpty;
    final badgeColor = hasAlert ? AppTheme.errorColor : AppTheme.tealAccent;
    final patientName = (v['patient_name'] ?? 'Patient').toString();
    final asaGrade = (v['asa_grade'] ?? 'I').toString();
    final bp = '${v['bp_systolic'] ?? '-'}/${v['bp_diastolic'] ?? '-'}';
    final spo2 = '${v['spo2_pct'] ?? '-'}%';
    final laCarpules = '${v['la_carpules'] ?? 0}';
    final laDrug = (v['la_drug'] ?? '2% Lidocaine w/ 1:100k Epi').toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.selection();
            HospitalDetailSheet.show(
              context,
              title: patientName,
              subtitle: 'ASA Grade $asaGrade Pre-Op Assessment',
              badge: hasAlert ? 'Safety Alert' : 'Cleared',
              icon: hasAlert
                  ? Icons.warning_amber_rounded
                  : Icons.verified_user_rounded,
              fields: [
                HospitalDetailField(
                  label: 'Blood Pressure',
                  value: '$bp mmHg',
                  icon: Icons.favorite_outline_rounded,
                ),
                HospitalDetailField(
                  label: 'Oxygen Saturation',
                  value: spo2,
                  icon: Icons.air_rounded,
                ),
                HospitalDetailField(
                  label: 'ASA Classification',
                  value: 'ASA $asaGrade',
                  icon: Icons.health_and_safety_outlined,
                ),
                HospitalDetailField(
                  label: 'Local Anesthetic',
                  value: '$laDrug ($laCarpules carpules)',
                  icon: Icons.medication_outlined,
                ),
                if (hasAlert)
                  HospitalDetailField(
                    label: 'Safety Alert',
                    value: alert,
                    icon: Icons.warning_amber_rounded,
                  ),
              ],
            );
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: hasAlert
                    ? AppTheme.errorColor.withValues(alpha: 0.55)
                    : borderColor,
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
                        color: badgeColor.withValues(
                          alpha: pureDark ? 0.22 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        hasAlert
                            ? Icons.warning_amber_rounded
                            : Icons.verified_user_rounded,
                        color: badgeColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patientName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'ASA $asaGrade • $laDrug',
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
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _VitalMetricPill(
                      label: 'BP $bp',
                      pureDark: pureDark,
                      borderColor: borderColor,
                    ),
                    _VitalMetricPill(
                      label: 'SpO2 $spo2',
                      pureDark: pureDark,
                      borderColor: borderColor,
                    ),
                    _VitalMetricPill(
                      label: 'LA $laCarpules carpules',
                      pureDark: pureDark,
                      borderColor: borderColor,
                    ),
                  ],
                ),
                if (hasAlert) ...[
                  const SizedBox(height: 9),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.errorColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.errorColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: AppTheme.errorColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'ALERT: $alert',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.errorColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFlowsheetsTab(
    BuildContext context, {
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
    required Color chevronBg,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    int countType(String t) => _flowsheets
        .where(
          (f) =>
              (f['specialty_type'] ?? '').toString().toLowerCase().contains(t),
        )
        .length;
    final visible = _filteredFlowsheets;

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          _VitalsKpiRow(
            items: [
              ('Sheets', _flowsheets.length, scheme.primary),
              ('Endo', countType('endo'), AppTheme.tealAccent),
              ('Ortho', countType('ortho'), AppTheme.warningColor),
              ('Implant', countType('implant'), AppTheme.successColor),
            ],
            cardColor: cardColor,
            borderColor: borderColor,
          ),
          const SizedBox(height: 12),
          HospitalSearchField(
            hintText: 'Search procedure, tooth #, patient, or UDI note...',
            onChanged: (v) => setState(() => _flowsheetSearch = v),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in const ['All', 'Endo', 'Ortho', 'Implant'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f),
                      selected: _flowsheetFilter == f,
                      showCheckmark: false,
                      backgroundColor: cardColor,
                      selectedColor: scheme.primary.withValues(alpha: 0.16),
                      side: BorderSide(
                        color: _flowsheetFilter == f
                            ? scheme.primary
                            : borderColor,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: _flowsheetFilter == f
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: _flowsheetFilter == f
                            ? scheme.primary
                            : scheme.onSurface,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      onSelected: (_) {
                        HapticUtils.selection();
                        setState(() => _flowsheetFilter = f);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (visible.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 30),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: HospitalEmptyState(
                icon: Icons.biotech_outlined,
                title: _flowsheets.isEmpty
                    ? 'No Endo/Ortho/Implant UDI flowsheets yet'
                    : 'No matching specialty sheets',
                subtitle: _flowsheets.isEmpty
                    ? 'Specialty flowsheets for endodontics, orthodontics, and implants appear here.'
                    : 'Switch specialty filter or clear your search query.',
              ),
            )
          else ...[
            HospitalSectionHeader(
              title: 'Specialty UDI Records (${visible.length})',
              subtitle: 'Tap any sheet for clinical metrics & traceability',
            ),
            const SizedBox(height: 10),
            for (final f in visible)
              _buildFlowsheetCard(
                context,
                f: f,
                pureDark: pureDark,
                cardColor: cardColor,
                borderColor: borderColor,
                chevronBg: chevronBg,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildFlowsheetCard(
    BuildContext context, {
    required Map<String, dynamic> f,
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
    required Color chevronBg,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cd = (f['clinical_data'] is Map)
        ? f['clinical_data'] as Map
        : const {};
    final specialty = (f['specialty_type'] ?? 'Specialty')
        .toString()
        .toUpperCase();
    final tooth = f['tooth_number'] != null ? '#${f['tooth_number']}' : null;
    final titleText =
        '${f['title'] ?? 'Specialty'}${tooth != null ? ' ($tooth)' : ''}';
    final patientName = (f['patient_name'] ?? 'Patient').toString();
    final primaryMetric = (cd['primary_metric'] ?? '').toString().trim();
    final udiNotes = (cd['notes_udi'] ?? '').toString().trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.selection();
            HospitalDetailSheet.show(
              context,
              title: titleText,
              subtitle: '$patientName • $specialty',
              badge: specialty,
              icon: Icons.biotech_rounded,
              fields: [
                HospitalDetailField(
                  label: 'Patient',
                  value: patientName,
                  icon: Icons.person_outline_rounded,
                ),
                if (tooth != null)
                  HospitalDetailField(
                    label: 'Tooth Notation',
                    value: tooth,
                    icon: Icons.medical_information_outlined,
                  ),
                if (primaryMetric.isNotEmpty)
                  HospitalDetailField(
                    label: 'Primary Clinical Metric',
                    value: primaryMetric,
                    icon: Icons.straighten_rounded,
                  ),
                if (udiNotes.isNotEmpty)
                  HospitalDetailField(
                    label: 'UDI / Traceability Notes',
                    value: udiNotes,
                    icon: Icons.qr_code_2_rounded,
                  ),
              ],
            );
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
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
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.biotech_rounded,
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              specialty,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                          if (tooth != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              'Tooth $tooth',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        titleText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$patientName${primaryMetric.isNotEmpty || udiNotes.isNotEmpty ? ' • $primaryMetric $udiNotes' : ''}'
                            .trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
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

class _VitalMetricPill extends StatelessWidget {
  const _VitalMetricPill({
    required this.label,
    required this.pureDark,
    required this.borderColor,
  });

  final String label;
  final bool pureDark;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: pureDark
            ? AppTheme.pureDarkContainerHigh
            : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: borderColor.withValues(alpha: 0.65)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
    );
  }
}

class _VitalsKpiRow extends StatelessWidget {
  const _VitalsKpiRow({
    required this.items,
    required this.cardColor,
    required this.borderColor,
  });

  final List<(String, int, Color)> items;
  final Color cardColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Text(
                    '${items[i].$2}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: items[i].$3,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    items[i].$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _LogVitalsSheet extends StatefulWidget {
  const _LogVitalsSheet({
    required this.api,
    required this.fixedPatientId,
    required this.patients,
  });
  final ApiServices api;
  final dynamic fixedPatientId;
  final List<Map<String, dynamic>> patients;

  @override
  State<_LogVitalsSheet> createState() => _LogVitalsSheetState();
}

class _LogVitalsSheetState extends State<_LogVitalsSheet> {
  final _bpSysCtrl = TextEditingController(text: '120');
  final _bpDiaCtrl = TextEditingController(text: '80');
  final _spo2Ctrl = TextEditingController(text: '99');
  final _laCtrl = TextEditingController(text: '1.5');
  String? _patientId;
  String _asa = 'I';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _patientId = widget.fixedPatientId?.toString();
  }

  @override
  void dispose() {
    _bpSysCtrl.dispose();
    _bpDiaCtrl.dispose();
    _spo2Ctrl.dispose();
    _laCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_patientId == null) {
      Get.snackbar(
        'Patient Required',
        'Please select a patient before saving vitals.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final res = await widget.api.post(
        '${ApiEndpoints.specialtyClinical}/vitals',
        data: {
          'patient_id': int.parse(_patientId!),
          'bp_systolic': int.tryParse(_bpSysCtrl.text.trim()) ?? 120,
          'bp_diastolic': int.tryParse(_bpDiaCtrl.text.trim()) ?? 80,
          'spo2_pct': int.tryParse(_spo2Ctrl.text.trim()) ?? 99,
          'asa_grade': _asa,
          'la_drug': '2% Lidocaine w/ 1:100k Epi',
          'la_carpules': double.tryParse(_laCtrl.text.trim()) ?? 0,
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        if (mounted) Navigator.pop(context, true);
      } else {
        Get.snackbar(
          'Vitals Log',
          '${res.data is Map ? res.data['message'] : 'Unable to save vitals'}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      Get.snackbar(
        'Vitals Log',
        'Network error while saving vitals log.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final sheetBg = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.monitor_heart_rounded,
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
                          'Record Pre-Op Vitals & LA Carpules',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '2% Lidocaine w/ 1:100k Epi safety check',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (widget.fixedPatientId == null) ...[
                DropdownButtonFormField<String>(
                  initialValue: _patientId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Patient *'),
                  items: widget.patients
                      .map(
                        (p) => DropdownMenuItem(
                          value: '${p['id']}',
                          child: Text(
                            '${p['first_name'] ?? ''} ${p['surname'] ?? ''}'
                                .trim(),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _patientId = v),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _bpSysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Systolic BP (mmHg)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _bpDiaCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Diastolic BP (mmHg)',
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
                      controller: _spo2Ctrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'SpO2 %'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _laCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'LA Carpules',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'ASA Physical Status',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final grade in const ['I', 'II', 'III', 'IV'])
                    ChoiceChip(
                      label: Text('ASA $grade'),
                      selected: _asa == grade,
                      showCheckmark: false,
                      onSelected: (_) {
                        HapticUtils.selection();
                        setState(() => _asa = grade);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.verified_user_rounded),
                label: Text(_saving ? 'Saving…' : 'Save Safety Log'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
