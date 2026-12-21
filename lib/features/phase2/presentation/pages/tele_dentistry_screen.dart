import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../../core/utils/treatment_formatter.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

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
  String _consultFilter = 'All';
  String _journeyFilter = 'All';
  String _consultSearch = '';
  String _journeySearch = '';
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
    final theme = Theme.of(context);
    final pureDark = _isPureDark(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
    final theme = Theme.of(context);
    final pureDark = _isPureDark(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _RespondJourneySheet(api: _api, journey: journey),
    );
    if (saved == true && mounted) unawaited(_loadData());
  }

  bool _isPureDark(BuildContext context) {
    return (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
  }

  ({String day, String month})? _parseDayMonth(String raw) {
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
              _auth.isPatient
                  ? 'Video consults & post-visit check-ins'
                  : 'Video triage rooms & recall alerts',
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
        //     tooltip: 'Refresh',
        //     icon: Icons.refresh_rounded,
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
              Divider(
                height: 1,
                thickness: 0.8,
                color: borderColor.withValues(alpha: 0.65),
              ),
              TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.label,
                labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w500,
                ),
                tabs: [
                  Tab(text: 'Video Consults (${_consults.length})'),
                  Tab(text: 'Post-Op & Recalls (${_journeys.length})'),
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
                _buildConsultsTab(context, pureDark, cardColor, borderColor),
                _buildJourneysTab(context, pureDark, cardColor, borderColor),
              ],
            ),
    );
  }

  Widget _buildConsultsTab(
    BuildContext context,
    bool pureDark,
    Color cardColor,
    Color borderColor,
  ) {
    final scheme = Theme.of(context).colorScheme;
    if (_consults.isEmpty) {
      return RefreshIndicator(
        color: scheme.primary,
        onRefresh: _loadData,
        child: ListView(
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
        ),
      );
    }

    final completedCount = _consults.where((c) {
      final st = (c['status'] ?? 'scheduled').toString().toLowerCase();
      return st.contains('complete') || st.contains('ended');
    }).length;
    final scheduledCount = _consults.length - completedCount;

    final filtered = _consults.where((c) {
      final st = (c['status'] ?? 'scheduled').toString().toLowerCase();
      final isDone = st.contains('complete') || st.contains('ended');
      if (_consultFilter == 'Completed' && !isDone) return false;
      if (_consultFilter == 'Scheduled' && isDone) return false;
      if (_consultSearch.trim().isNotEmpty) {
        final q = _consultSearch.trim().toLowerCase();
        final hay =
            '${c['patient_name'] ?? ''} ${c['doctor_name'] ?? ''} ${c['chief_complaint'] ?? ''} ${c['meeting_code'] ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          _TeleKpiRow(
            items: [
              ('Total', _consults.length, scheme.primary),
              ('Scheduled', scheduledCount, AppTheme.tealAccent),
              ('Completed', completedCount, AppTheme.successColor),
            ],
            cardColor: cardColor,
            borderColor: borderColor,
          ),
          const SizedBox(height: 12),
          HospitalSearchField(
            hintText: 'Search patient, doctor, complaint, or room code...',
            onChanged: (v) => setState(() => _consultSearch = v),
          ),
          const SizedBox(height: 10),
          _TeleFilterRow(
            options: const ['All', 'Scheduled', 'Completed'],
            selected: _consultFilter,
            cardColor: cardColor,
            borderColor: borderColor,
            pureDark: pureDark,
            onSelected: (v) => setState(() => _consultFilter = v),
          ),
          const SizedBox(height: 14),
          HospitalSectionHeader(
            title: 'Video Consultations (${filtered.length})',
            subtitle: 'Tap to inspect room details or join call',
          ),
          const SizedBox(height: 10),
          if (filtered.isEmpty)
            HospitalEmptyState(
              icon: Icons.videocam_outlined,
              title: 'No $_consultFilter consults',
              subtitle: 'Switch filter above to view all video consultations.',
            )
          else
            ...filtered.map((c) {
              final url = (c['meeting_url'] ?? '').toString();
              final status = (c['status'] ?? 'scheduled').toString();
              final roomCode = (c['meeting_code'] ?? 'ROOM').toString();
              final patientName = (c['patient_name'] ?? 'Patient').toString();
              final doctorName = (c['doctor_name'] ?? '').toString().trim();
              final doctorLabel = doctorName.isNotEmpty
                  ? 'Dr. $doctorName'
                  : 'Assigned Dentist';
              final complaint = (c['chief_complaint'] ?? '').toString().trim();
              final rawAt = (c['scheduled_at'] ?? '').toString();
              final formattedAt = formatDisplayDate(rawAt);
              final title = _auth.isPatient
                  ? (complaint.isNotEmpty ? complaint : doctorLabel)
                  : patientName;
              final subtitleParts = <String>[
                if (!_auth.isPatient && complaint.isNotEmpty) complaint,
                doctorLabel,
                if (formattedAt.isNotEmpty && formattedAt != '-') formattedAt,
              ];

              return _TeleRecordCard(
                dateParts: _parseDayMonth(rawAt),
                fallbackIcon: Icons.videocam_rounded,
                status: status,
                tag: roomCode,
                title: title,
                subtitle: subtitleParts.join(' • '),
                cardColor: cardColor,
                borderColor: borderColor,
                pureDark: pureDark,
                actions: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      HapticUtils.selection();
                      unawaited(Clipboard.setData(ClipboardData(text: url)));
                      Get.snackbar('Copied', 'Meeting URL copied.');
                    },
                    icon: const Icon(Icons.copy, size: 15),
                    label: const Text('Copy URL'),
                  ),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _launchRoom(url),
                    icon: const Icon(Icons.video_call_rounded, size: 16),
                    label: const Text('Join Room'),
                  ),
                ],
                onTap: () => HospitalDetailSheet.show(
                  context,
                  title: title,
                  subtitle: '$roomCode • $doctorLabel',
                  badge: status,
                  icon: Icons.videocam_rounded,
                  fields: [
                    HospitalDetailField(
                      label: 'Room Code',
                      value: roomCode,
                      icon: Icons.meeting_room_outlined,
                    ),
                    HospitalDetailField(
                      label: 'Dentist',
                      value: doctorLabel,
                      icon: Icons.medical_services_outlined,
                    ),
                    if (formattedAt.isNotEmpty && formattedAt != '-')
                      HospitalDetailField(
                        label: 'Scheduled Time',
                        value: formattedAt,
                        icon: Icons.schedule_rounded,
                      ),
                    if (complaint.isNotEmpty)
                      HospitalDetailField(
                        label: 'Chief Complaint',
                        value: complaint,
                        icon: Icons.notes_rounded,
                      ),
                  ],
                  actions: [
                    OutlinedButton.icon(
                      onPressed: () {
                        HapticUtils.selection();
                        unawaited(Clipboard.setData(ClipboardData(text: url)));
                        Get.snackbar('Copied', 'Meeting URL copied.');
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy URL'),
                    ),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        _launchRoom(url);
                      },
                      icon: const Icon(Icons.video_call_rounded, size: 18),
                      label: const Text('Join Room'),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildJourneysTab(
    BuildContext context,
    bool pureDark,
    Color cardColor,
    Color borderColor,
  ) {
    final scheme = Theme.of(context).colorScheme;
    if (_journeys.isEmpty) {
      return RefreshIndicator(
        color: scheme.primary,
        onRefresh: _loadData,
        child: ListView(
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
        ),
      );
    }

    bool isRedFlag(Map<String, dynamic> j) =>
        j['pain_flag'] == true ||
        j['pain_flag'] == 1 ||
        j['swelling_flag'] == true ||
        j['swelling_flag'] == 1 ||
        j['bleeding_flag'] == true ||
        j['bleeding_flag'] == 1;

    final redFlagCount = _journeys.where(isRedFlag).length;
    final pendingCount = _journeys.where((j) {
      final st = (j['status'] ?? 'pending').toString().toLowerCase();
      return !st.contains('complete') && !st.contains('respond');
    }).length;

    final filtered = _journeys.where((j) {
      final st = (j['status'] ?? 'pending').toString().toLowerCase();
      final redFlag = isRedFlag(j);
      final done = st.contains('complete') || st.contains('respond');
      if (_journeyFilter == 'Red Flag' && !redFlag) return false;
      if (_journeyFilter == 'Completed' && !done) return false;
      if (_journeyFilter == 'Pending' && done) return false;
      if (_journeySearch.trim().isNotEmpty) {
        final q = _journeySearch.trim().toLowerCase();
        final hay =
            '${j['patient_name'] ?? ''} ${j['journey_type'] ?? ''} ${j['patient_notes'] ?? ''} ${j['status'] ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          _TeleKpiRow(
            items: [
              ('Total', _journeys.length, scheme.primary),
              ('Pending', pendingCount, AppTheme.warningColor),
              ('Red Flags', redFlagCount, AppTheme.errorColor),
            ],
            cardColor: cardColor,
            borderColor: borderColor,
          ),
          const SizedBox(height: 12),
          HospitalSearchField(
            hintText: 'Search patient, recall type, or clinical notes...',
            onChanged: (v) => setState(() => _journeySearch = v),
          ),
          const SizedBox(height: 10),
          _TeleFilterRow(
            options: const ['All', 'Pending', 'Completed', 'Red Flag'],
            selected: _journeyFilter,
            cardColor: cardColor,
            borderColor: borderColor,
            pureDark: pureDark,
            onSelected: (v) => setState(() => _journeyFilter = v),
          ),
          const SizedBox(height: 14),
          HospitalSectionHeader(
            title: 'Post-Op & Recall Check-Ins (${filtered.length})',
            subtitle: 'Submit symptom check-ins & monitor recovery alerts',
          ),
          const SizedBox(height: 10),
          if (filtered.isEmpty)
            HospitalEmptyState(
              icon: Icons.favorite_outline_rounded,
              title: 'No $_journeyFilter check-ins',
              subtitle: 'Switch filter above to view all recovery check-ins.',
            )
          else
            ...filtered.map((j) {
              final pain = j['pain_flag'] == true || j['pain_flag'] == 1;
              final swelling =
                  j['swelling_flag'] == true || j['swelling_flag'] == 1;
              final bleeding =
                  j['bleeding_flag'] == true || j['bleeding_flag'] == 1;
              final redFlag = pain || swelling || bleeding;
              final status = (j['status'] ?? 'pending').toString();
              final badgeLabel = redFlag ? 'Red Flag' : status;
              final journeyType =
                  (j['journey_type'] ?? 'Recovery Check-In').toString();
              final patientName = (j['patient_name'] ?? 'Patient').toString();
              final rawDue = (j['due_at'] ?? '').toString();
              final formattedDue = formatDisplayDate(rawDue);
              final comfort = j['symptom_score'];
              final notes = (j['patient_notes'] ?? '').toString().trim();

              final title = _auth.isPatient
                  ? journeyType
                  : patientName;
              final subtitleParts = <String>[
                if (!_auth.isPatient && journeyType.isNotEmpty) journeyType,
                if (formattedDue.isNotEmpty && formattedDue != '-')
                  'Due $formattedDue',
                if (comfort != null) 'Comfort $comfort/5',
              ];

              return _TeleRecordCard(
                dateParts: _parseDayMonth(rawDue),
                fallbackIcon: Icons.favorite_outline_rounded,
                status: badgeLabel,
                tag: 'Check-In',
                title: title,
                subtitle: subtitleParts.join(' • '),
                cardColor: cardColor,
                borderColor: borderColor,
                pureDark: pureDark,
                actions: [
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _openRespondSheet(j),
                    icon: const Icon(Icons.fact_check_outlined, size: 15),
                    label: const Text('Check-In'),
                  ),
                ],
                onTap: () => HospitalDetailSheet.show(
                  context,
                  title: title,
                  subtitle: formattedDue.isNotEmpty
                      ? 'Due $formattedDue'
                      : 'Post-op check-in',
                  badge: badgeLabel,
                  icon: Icons.favorite_outline_rounded,
                  fields: [
                    HospitalDetailField(
                      label: 'Check-In Type',
                      value: journeyType,
                      icon: Icons.medical_information_outlined,
                    ),
                    if (comfort != null)
                      HospitalDetailField(
                        label: 'Comfort Score',
                        value: '$comfort / 5',
                        icon: Icons.sentiment_satisfied_outlined,
                      ),
                    if (redFlag)
                      HospitalDetailField(
                        label: 'Symptom Flags',
                        value: [
                          if (pain) 'Severe Pain',
                          if (swelling) 'Swelling',
                          if (bleeding) 'Active Bleeding',
                        ].join(', '),
                        icon: Icons.warning_amber_rounded,
                      ),
                    if (notes.isNotEmpty)
                      HospitalDetailField(
                        label: 'Patient Notes',
                        value: notes,
                        icon: Icons.notes_rounded,
                      ),
                  ],
                  actions: [
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        _openRespondSheet(j);
                      },
                      icon: const Icon(Icons.fact_check_outlined, size: 18),
                      label: const Text('Submit Check-In'),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _TeleFilterRow extends StatelessWidget {
  const _TeleFilterRow({
    required this.options,
    required this.selected,
    required this.cardColor,
    required this.borderColor,
    required this.pureDark,
    required this.onSelected,
  });

  final List<String> options;
  final String selected;
  final Color cardColor;
  final Color borderColor;
  final bool pureDark;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((option) {
          final isSelected = selected == option;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(option),
              selected: isSelected,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              backgroundColor: cardColor,
              selectedColor: scheme.primary.withValues(
                alpha: pureDark ? 0.22 : 0.14,
              ),
              labelStyle: TextStyle(
                color: isSelected ? scheme.primary : scheme.onSurface,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12.5,
              ),
              side: BorderSide(
                color: isSelected ? scheme.primary : borderColor,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onSelected: (_) {
                HapticUtils.selection();
                onSelected(option);
              },
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _TeleRecordCard extends StatelessWidget {
  const _TeleRecordCard({
    required this.dateParts,
    required this.fallbackIcon,
    required this.status,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.cardColor,
    required this.borderColor,
    required this.pureDark,
    required this.actions,
    required this.onTap,
  });

  final ({String day, String month})? dateParts;
  final IconData fallbackIcon;
  final String status;
  final String tag;
  final String title;
  final String subtitle;
  final Color cardColor;
  final Color borderColor;
  final bool pureDark;
  final List<Widget> actions;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final dateBoxSurface = scheme.primary.withValues(
      alpha: pureDark ? 0.16 : 0.08,
    );
    final chevronBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.45 : 0.55);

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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                          if (subtitle.isNotEmpty) ...[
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
                          ],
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
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: actions,
                  ),
                ],
              ],
            ),
          ),
        ),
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
    if (!widget.isPatient && _patientId == null) {
      Get.snackbar(
        'Patient Required',
        'Please select a patient for this video consult room.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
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
      } else {
        Get.snackbar(
          'Video Consult',
          '${res.data is Map ? res.data['message'] : 'Unable to create room'}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      Get.snackbar(
        'Video Consult',
        'Network error while creating tele-consult room.',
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        6,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.videocam_rounded,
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
                        'Schedule Video Triage Room',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Generates a live meeting link for consultation',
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
            const SizedBox(height: 14),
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
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.video_call_rounded),
              label: Text(_saving ? 'Creating...' : 'Create Room'),
            ),
          ],
        ),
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
      } else {
        Get.snackbar(
          'Post-Op Check-In',
          '${res.data is Map ? res.data['message'] : 'Unable to submit check-in'}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      Get.snackbar(
        'Post-Op Check-In',
        'Network error while submitting check-in.',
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
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        6,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.fact_check_outlined,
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
                        'Post-Op Symptom Check-In',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Log recovery score and red-flag symptoms',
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
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              initialValue: _score,
              decoration: const InputDecoration(
                labelText: 'Comfort Score (1-5)',
              ),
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
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  CheckboxListTile(
                    value: _pain,
                    dense: true,
                    title: const Text('Severe Pain'),
                    onChanged: (v) => setState(() => _pain = v ?? false),
                  ),
                  Divider(height: 1, color: borderColor.withValues(alpha: 0.6)),
                  CheckboxListTile(
                    value: _swelling,
                    dense: true,
                    title: const Text('Swelling'),
                    onChanged: (v) => setState(() => _swelling = v ?? false),
                  ),
                  Divider(height: 1, color: borderColor.withValues(alpha: 0.6)),
                  CheckboxListTile(
                    value: _bleeding,
                    dense: true,
                    title: const Text('Active Bleeding'),
                    onChanged: (v) => setState(() => _bleeding = v ?? false),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Patient Notes'),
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
              icon: const Icon(Icons.check_rounded),
              label: Text(_saving ? 'Submitting...' : 'Submit Check-In'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeleKpiRow extends StatelessWidget {
  const _TeleKpiRow({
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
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
                      fontSize: 11,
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
