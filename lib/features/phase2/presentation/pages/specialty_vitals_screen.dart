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
    final theme = Theme.of(context);
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _LogVitalsSheet(
        api: _api,
        fixedPatientId: widget.patientId,
        patients: _patients,
      ),
    );
    if (saved == true && mounted) unawaited(_loadData());
  }

  @override
  Widget build(BuildContext context) {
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

    final tabBar = TabBar(
      controller: _tabController,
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
              if (_vitals.isEmpty)
                const HospitalEmptyState(
                  icon: Icons.monitor_heart_outlined,
                  title: 'No chairside vitals or LA logs recorded',
                )
              else
                ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                  itemCount: _vitals.length,
                  itemBuilder: (_, idx) {
                    final v = _vitals[idx];
                    final alert = (v['safety_alert'] ?? '').toString();
                    final hasAlert = alert.isNotEmpty;
                    final badgeColor = hasAlert
                        ? AppTheme.errorColor
                        : AppTheme.tealAccent;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: cardColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: borderColor),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              hasAlert
                                  ? Icons.warning_amber_rounded
                                  : Icons.verified_user_rounded,
                              color: badgeColor,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            '${v['patient_name'] ?? 'Patient'} • ASA ${v['asa_grade'] ?? 'I'}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            'BP ${v['bp_systolic'] ?? '-'}/${v['bp_diastolic'] ?? '-'} • SpO2 ${v['spo2_pct'] ?? '-'}% • LA ${v['la_carpules'] ?? 0} carpules${hasAlert ? '\nALERT: $alert' : ''}',
                          ),
                        ),
                      ),
                    );
                  },
                ),
              if (_flowsheets.isEmpty)
                const HospitalEmptyState(
                  icon: Icons.biotech_outlined,
                  title: 'No Endo/Ortho/Implant UDI flowsheets yet',
                )
              else
                ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                  itemCount: _flowsheets.length,
                  itemBuilder: (_, idx) {
                    final f = _flowsheets[idx];
                    final cd = (f['clinical_data'] is Map)
                        ? f['clinical_data'] as Map
                        : const {};
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: cardColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: borderColor),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: Container(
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
                          title: Text(
                            '${f['title'] ?? 'Specialty'} ${f['tooth_number'] != null ? '(#${f['tooth_number']})' : ''}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${f['patient_name'] ?? 'Patient'} • ${(f['specialty_type'] ?? '').toString().toUpperCase()}\n${cd['primary_metric'] ?? ''} ${cd['notes_udi'] ?? ''}',
                          ),
                        ),
                      ),
                    );
                  },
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
              onPressed: _openVitalsSheet,
              icon: const Icon(Icons.monitor_heart_rounded),
              label: const Text('Log Vitals / LA'),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      drawer: widget.patientId == null ? const RoleBasedDrawer() : null,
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
        title: const Text('Vitals & Specialty Sheets'),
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
        onPressed: _openVitalsSheet,
        icon: const Icon(Icons.monitor_heart_rounded),
        label: const Text('Log Vitals / LA'),
      ),
      body: bodyContent,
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
    if (_patientId == null) return;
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
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Record Pre-Op Vitals & LA Carpules',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (widget.fixedPatientId == null)
            DropdownButtonFormField<String>(
              initialValue: _patientId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Patient *'),
              items: widget.patients
                  .map(
                    (p) => DropdownMenuItem(
                      value: '${p['id']}',
                      child: Text(
                        '${p['first_name'] ?? ''} ${p['surname'] ?? ''}'.trim(),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _patientId = v),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _bpSysCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Systolic BP'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _bpDiaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Diastolic BP'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _spo2Ctrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'SpO2 %'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _asa,
                  decoration: const InputDecoration(labelText: 'ASA Grade'),
                  items: const [
                    DropdownMenuItem(value: 'I', child: Text('ASA I')),
                    DropdownMenuItem(value: 'II', child: Text('ASA II')),
                    DropdownMenuItem(value: 'III', child: Text('ASA III')),
                    DropdownMenuItem(value: 'IV', child: Text('ASA IV')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _asa = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _laCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'LA Carpules Used'),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save Safety Log'),
          ),
        ],
      ),
    );
  }
}
