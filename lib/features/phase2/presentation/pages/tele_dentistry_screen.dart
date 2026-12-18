import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class TeleDentistryScreen extends StatefulWidget {
  const TeleDentistryScreen({super.key});

  @override
  State<TeleDentistryScreen> createState() => _TeleDentistryScreenState();
}

class _TeleDentistryScreenState extends State<TeleDentistryScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  late TabController _tabController;

  bool _loading = true;
  List<Map<String, dynamic>> _consults = [];
  List<Map<String, dynamic>> _journeys = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _doctors = [];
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
      final res = await _api.get('${ApiEndpoints.teleDentistry}/overview');
      if (res.data is Map && res.data['data'] is Map) {
        final d = res.data['data'] as Map;
        _consults = ((d['consults'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _journeys = ((d['journeys'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _patients = ((d['patients'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _doctors = ((d['doctors'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Tele-Dentistry',
          'Could not load tele-consults or journeys.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _launchRoom(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) {
      await Clipboard.setData(ClipboardData(text: url));
      Get.snackbar(
        'Room Link Copied',
        url,
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.inAppBrowserView,
        browserConfiguration: const BrowserConfiguration(showTitle: true),
      );
      if (opened) return;
    } catch (_) {}

    try {
      final openedWebView = await launchUrl(uri, mode: LaunchMode.inAppWebView);
      if (openedWebView) return;
    } catch (_) {}

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      await Clipboard.setData(ClipboardData(text: url));
      Get.snackbar(
        'Room Link Copied',
        url,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _openCreateConsultSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CreateTeleConsultSheet(
        api: _api,
        isPatient: _auth.isPatient,
        patients: _patients,
        doctors: _doctors,
      ),
    );
    if (saved == true && mounted) unawaited(_loadData());
  }

  Future<void> _openRespondSheet(Map<String, dynamic> journey) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _RespondJourneySheet(api: _api, journey: journey),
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

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: cardColor,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Tele-Dentistry & Recalls',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Video consults & post-visit check-ins',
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
        actions: [
          AppBarActionButton(
            tooltip: 'Refresh',
            icon: Icons.refresh_rounded,
            onPressed: () {
              HapticUtils.light();
              _loadData();
            },
          ),
          const SizedBox(width: 12),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight + 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Divider(
                height: 1,
                thickness: 0.8,
                color: borderColor.withValues(alpha: 0.65),
              ),
              TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(text: 'Video Consults'),
                  Tab(text: 'Post-Op & Recalls'),
                ],
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          HapticUtils.medium();
          _openCreateConsultSheet();
        },
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.videocam_rounded),
        label: const Text(
          'New Video Consult',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                RefreshIndicator(
                  color: scheme.primary,
                  onRefresh: _loadData,
                  child: _consults.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(32),
                          children: const [
                            SizedBox(height: 72),
                            HospitalEmptyState(
                              icon: Icons.videocam_outlined,
                              title: 'No video consults scheduled yet',
                              subtitle:
                                  'Tap New Video Consult below to request an online dental consultation.',
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                          itemCount: _consults.length,
                          itemBuilder: (_, idx) {
                            final c = _consults[idx];
                            final url = (c['meeting_url'] ?? '').toString();
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(15),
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
                                            alpha: pureDark ? 0.22 : 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.videocam_rounded,
                                          color: scheme.primary,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          '${c['meeting_code'] ?? 'ROOM'} • ${c['patient_name'] ?? 'Patient'}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      HospitalStatusBadge(
                                        label: (c['status'] ?? 'scheduled')
                                            .toString(),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${c['doctor_name'] != null ? 'Dr. ${c['doctor_name']} • ' : ''}${c['scheduled_at'] ?? ''}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  if ((c['chief_complaint'] ?? '')
                                      .toString()
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text('${c['chief_complaint']}'),
                                  ],
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () {
                                          HapticUtils.selection();
                                          unawaited(
                                            Clipboard.setData(
                                              ClipboardData(text: url),
                                            ),
                                          );
                                          Get.snackbar(
                                            'Copied',
                                            'Meeting URL copied.',
                                          );
                                        },
                                        icon: const Icon(Icons.copy, size: 16),
                                        label: const Text('Copy URL'),
                                      ),
                                      const SizedBox(width: 6),
                                      FilledButton.icon(
                                        onPressed: () => _launchRoom(url),
                                        icon: const Icon(
                                          Icons.video_call_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Join Room'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                RefreshIndicator(
                  color: scheme.primary,
                  onRefresh: _loadData,
                  child: _journeys.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(32),
                          children: const [
                            SizedBox(height: 72),
                            HospitalEmptyState(
                              icon: Icons.favorite_outline_rounded,
                              title: 'No post-op or recall check-ins queued',
                              subtitle:
                                  'Follow-up recovery check-ins from your dentist will appear here.',
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                          itemCount: _journeys.length,
                          itemBuilder: (_, idx) {
                            final j = _journeys[idx];
                            final redFlag =
                                j['pain_flag'] == true ||
                                j['pain_flag'] == 1 ||
                                j['swelling_flag'] == true ||
                                j['swelling_flag'] == 1 ||
                                j['bleeding_flag'] == true ||
                                j['bleeding_flag'] == 1;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: cardColor,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: redFlag
                                      ? scheme.error.withValues(alpha: 0.45)
                                      : borderColor,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color:
                                          (redFlag
                                                  ? scheme.error
                                                  : AppTheme.tealAccent)
                                              .withValues(
                                                alpha: pureDark ? 0.22 : 0.12,
                                              ),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(
                                      Icons.favorite_outline_rounded,
                                      color: redFlag
                                          ? scheme.error
                                          : AppTheme.tealAccent,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${j['patient_name'] ?? 'Patient'} • ${j['journey_type'] ?? ''}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Due: ${j['due_at'] ?? ''} • Status: ${j['status'] ?? 'pending'}${j['symptom_score'] != null ? ' • Comfort: ${j['symptom_score']}/5' : ''}${redFlag ? ' • RED FLAG' : ''}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.tonal(
                                    onPressed: () => _openRespondSheet(j),
                                    child: const Text('Check-In'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class _CreateTeleConsultSheet extends StatefulWidget {
  const _CreateTeleConsultSheet({
    required this.api,
    required this.isPatient,
    required this.patients,
    required this.doctors,
  });
  final ApiServices api;
  final bool isPatient;
  final List<Map<String, dynamic>> patients;
  final List<Map<String, dynamic>> doctors;

  @override
  State<_CreateTeleConsultSheet> createState() =>
      _CreateTeleConsultSheetState();
}

class _CreateTeleConsultSheetState extends State<_CreateTeleConsultSheet> {
  final _complaintCtrl = TextEditingController();
  String? _patientId;
  String? _doctorId;
  bool _saving = false;

  @override
  void dispose() {
    _complaintCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!widget.isPatient && _patientId == null) return;
    setState(() => _saving = true);
    try {
      final res = await widget.api.post(
        '${ApiEndpoints.teleDentistry}/consults',
        data: {
          if (_patientId != null) 'patient_id': int.parse(_patientId!),
          if (_doctorId != null) 'doctor_id': int.parse(_doctorId!),
          'scheduled_at': DateTime.now()
              .add(const Duration(minutes: 30))
              .toIso8601String(),
          'chief_complaint': _complaintCtrl.text.trim(),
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
            'Schedule Video Triage Room',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (!widget.isPatient)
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
          if (widget.doctors.isNotEmpty) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              initialValue: _doctorId,
              decoration: const InputDecoration(labelText: 'Dentist'),
              items: [
                const DropdownMenuItem<String?>(child: Text('Any Dentist')),
                ...widget.doctors.map(
                  (d) => DropdownMenuItem(
                    value: '${d['id']}',
                    child: Text('Dr. ${d['name'] ?? ''}'),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => _doctorId = v),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _complaintCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Chief Complaint'),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Creating…' : 'Create Room'),
          ),
        ],
      ),
    );
  }
}

class _RespondJourneySheet extends StatefulWidget {
  const _RespondJourneySheet({required this.api, required this.journey});
  final ApiServices api;
  final Map<String, dynamic> journey;

  @override
  State<_RespondJourneySheet> createState() => _RespondJourneySheetState();
}

class _RespondJourneySheetState extends State<_RespondJourneySheet> {
  final _notesCtrl = TextEditingController();
  int _score = 5;
  bool _pain = false;
  bool _swelling = false;
  bool _bleeding = false;
  bool _saving = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final res = await widget.api.post(
        '${ApiEndpoints.teleDentistry}/journeys/${widget.journey['id']}/respond',
        data: {
          'symptom_score': _score,
          'pain_flag': _pain,
          'swelling_flag': _swelling,
          'bleeding_flag': _bleeding,
          'patient_notes': _notesCtrl.text.trim(),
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
            'Post-Op Symptom Check-In',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            initialValue: _score,
            decoration: const InputDecoration(labelText: 'Comfort Score (1-5)'),
            items: const [
              DropdownMenuItem(value: 5, child: Text('5 - Comfortable')),
              DropdownMenuItem(value: 4, child: Text('4 - Mild Soreness')),
              DropdownMenuItem(value: 3, child: Text('3 - Moderate Pain')),
              DropdownMenuItem(value: 2, child: Text('2 - Strong Pain')),
              DropdownMenuItem(value: 1, child: Text('1 - Emergency')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _score = v);
            },
          ),
          CheckboxListTile(
            value: _pain,
            title: const Text('Severe Pain'),
            onChanged: (v) => setState(() => _pain = v ?? false),
          ),
          CheckboxListTile(
            value: _swelling,
            title: const Text('Swelling'),
            onChanged: (v) => setState(() => _swelling = v ?? false),
          ),
          CheckboxListTile(
            value: _bleeding,
            title: const Text('Active Bleeding'),
            onChanged: (v) => setState(() => _bleeding = v ?? false),
          ),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(labelText: 'Patient Notes'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Submitting…' : 'Submit Check-In'),
          ),
        ],
      ),
    );
  }
}
