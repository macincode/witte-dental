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
import '../../../shared/widgets/theme_aware_app_bar.dart';

class WaitlistScreen extends StatefulWidget {
  const WaitlistScreen({super.key});

  @override
  State<WaitlistScreen> createState() => _WaitlistScreenState();
}

class _WaitlistScreenState extends State<WaitlistScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _loading = true;
  List<Map<String, dynamic>> _entries = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _doctors = [];
  String _searchQuery = '';
  String _filter = 'All';
  Worker? _hospitalWorker;

  static const _filters = ['All', 'Waiting', 'Notified', 'Urgent', 'VIP'];

  @override
  void initState() {
    super.initState();
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_loadData());
    });
    _loadData();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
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
      final res = await _api.get('${ApiEndpoints.waitlist}/overview');
      if (res.data is Map && res.data['data'] is Map) {
        final d = res.data['data'] as Map;
        _entries = ((d['entries'] as List?) ?? const [])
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
          'Standby Waitlist',
          'Could not load waitlist queue.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updateStatus(int id, String status) async {
    try {
      final res = await _api.put(
        '${ApiEndpoints.waitlist}/$id/status',
        data: {'status': status},
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        Get.snackbar(
          'Waitlist Updated',
          status == 'notified'
              ? 'Patient notified of available slot.'
              : 'Waitlist entry marked as booked.',
          snackPosition: SnackPosition.BOTTOM,
        );
        unawaited(_loadData());
      } else {
        Get.snackbar(
          'Waitlist',
          '${res.data is Map ? res.data['message'] : 'Unable to update entry.'}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      Get.snackbar(
        'Waitlist',
        'Unable to update entry.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _openAddSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddWaitlistSheet(
        api: _api,
        isPatient: _auth.isPatient,
        patients: _patients,
        doctors: _doctors,
      ),
    );
    if (saved == true && mounted) unawaited(_loadData());
  }

  List<Map<String, dynamic>> get _filteredEntries {
    final q = _searchQuery.trim().toLowerCase();
    return _entries.where((w) {
      final st = (w['status'] ?? 'waiting').toString().toLowerCase();
      final priority = (w['priority'] ?? 'normal').toString().toLowerCase();
      switch (_filter) {
        case 'Waiting':
          if (st != 'waiting') return false;
        case 'Notified':
          if (st != 'notified') return false;
        case 'Urgent':
          if (priority != 'urgent') return false;
        case 'VIP':
          if (priority != 'vip') return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${w['patient_name'] ?? ''} ${w['doctor_name'] ?? ''} ${w['preferred_slot'] ?? ''} ${w['preferred_date'] ?? ''} ${w['service_notes'] ?? ''} $priority $st'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  void _openEntryDetail(
    BuildContext context,
    Map<String, dynamic> w,
    bool isClinic,
  ) {
    final st = (w['status'] ?? 'waiting').toString();
    final priority = (w['priority'] ?? 'normal').toString().toUpperCase();
    final patientName = (w['patient_name'] ?? 'Patient').toString();
    final doctorName = (w['doctor_name'] ?? '').toString().trim();
    final date = (w['preferred_date'] ?? 'Flexible').toString();
    final slot = (w['preferred_slot'] ?? 'Any Slot').toString();
    final notes = (w['service_notes'] ?? '').toString().trim();
    final id = int.tryParse('${w['id']}') ?? 0;

    HospitalDetailSheet.show(
      context,
      title: patientName,
      subtitle: '$priority priority standby request',
      badge: st,
      icon: Icons.hourglass_top_rounded,
      fields: [
        HospitalDetailField(
          label: 'Priority Tier',
          value: priority,
          icon: Icons.flag_outlined,
        ),
        HospitalDetailField(
          label: 'Preferred Date',
          value: date,
          icon: Icons.calendar_today_outlined,
        ),
        HospitalDetailField(
          label: 'Preferred Slot',
          value: slot,
          icon: Icons.schedule_rounded,
        ),
        if (doctorName.isNotEmpty)
          HospitalDetailField(
            label: 'Preferred Dentist',
            value: 'Dr. $doctorName',
            icon: Icons.medical_services_outlined,
          ),
        if (notes.isNotEmpty)
          HospitalDetailField(
            label: 'Clinical Notes',
            value: notes,
            icon: Icons.notes_rounded,
          ),
      ],
      actions: isClinic && (st == 'waiting' || st == 'notified')
          ? [
              if (st == 'waiting')
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _updateStatus(id, 'notified');
                  },
                  icon: const Icon(
                    Icons.notifications_active_outlined,
                    size: 16,
                  ),
                  label: const Text('Notify Slot'),
                ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _updateStatus(id, 'booked');
                },
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const Text('Mark Booked'),
              ),
            ]
          : const [],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isClinic = !_auth.isPatient;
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

    final waitingCount = _entries
        .where((e) => (e['status'] ?? 'waiting').toString() == 'waiting')
        .length;
    final notifiedCount = _entries
        .where((e) => (e['status'] ?? '').toString() == 'notified')
        .length;
    final urgentCount = _entries
        .where(
          (e) =>
              (e['priority'] ?? '').toString().toLowerCase() == 'urgent' ||
              (e['priority'] ?? '').toString().toLowerCase() == 'vip',
        )
        .length;
    final visible = _filteredEntries;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: ThemeAwareAppBar(
        title: 'Standby Waitlist',
        subtitle: _entries.isEmpty
            ? 'Priority slot notifications'
            : '$waitingCount waiting • ${_entries.length} total',
        showDrawerLogo: true,
        // Preserved Refresh action for reuse:
        // actions: [
        //   AppBarActionButton(
        //     tooltip: 'Refresh',
        //     icon: Icons.refresh_rounded,
        //     onPressed: () {
        //       HapticUtils.light();
        //       _loadData();
        //     },
        //   ),
        // ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          HapticUtils.medium();
          _openAddSheet();
        },
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Join Waitlist',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              color: scheme.primary,
              onRefresh: _loadData,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                children: [
                  _WaitlistSummaryStrip(
                    items: [
                      ('Total', _entries.length, scheme.primary),
                      ('Waiting', waitingCount, AppTheme.warningColor),
                      ('Notified', notifiedCount, AppTheme.tealAccent),
                      ('Priority', urgentCount, AppTheme.errorColor),
                    ],
                    cardColor: cardColor,
                    borderColor: borderColor,
                  ),
                  const SizedBox(height: 12),
                  HospitalSearchField(
                    hintText: 'Search patient, dentist, slot, or notes...',
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final f in _filters)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(f),
                              selected: _filter == f,
                              showCheckmark: false,
                              backgroundColor: cardColor,
                              selectedColor: scheme.primary.withValues(
                                alpha: 0.16,
                              ),
                              side: BorderSide(
                                color: _filter == f
                                    ? scheme.primary
                                    : borderColor,
                              ),
                              labelStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: _filter == f
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: _filter == f
                                    ? scheme.primary
                                    : scheme.onSurface,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              onSelected: (_) {
                                HapticUtils.selection();
                                setState(() => _filter = f);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (visible.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 30,
                      ),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: HospitalEmptyState(
                        icon: Icons.hourglass_empty_rounded,
                        title: _entries.isEmpty
                            ? 'Standby waitlist is empty'
                            : 'No matching waitlist entries',
                        subtitle: _entries.isEmpty
                            ? 'Join the standby list to get notified if an earlier appointment opens up.'
                            : 'Try changing the filter chip or clearing your search query.',
                      ),
                    )
                  else ...[
                    HospitalSectionHeader(
                      title: 'Standby Queue (${visible.length})',
                      subtitle:
                          'Tap any card to review preferred slot & actions',
                    ),
                    const SizedBox(height: 10),
                    for (final w in visible)
                      _buildWaitlistCard(
                        context,
                        w: w,
                        isClinic: isClinic,
                        pureDark: pureDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        chevronBg: chevronBg,
                      ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildWaitlistCard(
    BuildContext context, {
    required Map<String, dynamic> w,
    required bool isClinic,
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
    required Color chevronBg,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final st = (w['status'] ?? 'waiting').toString();
    final priority = (w['priority'] ?? 'normal').toString().toLowerCase();
    final priorityColor = priority == 'urgent'
        ? scheme.error
        : priority == 'vip'
        ? AppTheme.tertiaryColor
        : scheme.primary;
    final id = int.tryParse('${w['id']}') ?? 0;
    final notes = (w['service_notes'] ?? '').toString().trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.selection();
            _openEntryDetail(context, w, isClinic);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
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
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: priorityColor.withValues(
                          alpha: pureDark ? 0.22 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        priority == 'urgent'
                            ? Icons.priority_high_rounded
                            : priority == 'vip'
                            ? Icons.star_outline_rounded
                            : Icons.hourglass_top_rounded,
                        color: priorityColor,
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
                              HospitalStatusBadge(label: st),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: priorityColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  priority.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: priorityColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${w['patient_name'] ?? 'Patient'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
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
                const SizedBox(height: 9),
                Text(
                  '${w['preferred_date'] ?? 'Flexible'} • ${w['preferred_slot'] ?? 'Any Slot'}${w['doctor_name'] != null ? ' • Dr. ${w['doctor_name']}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    notes,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.85),
                    ),
                  ),
                ],
                if (isClinic && (st == 'waiting' || st == 'notified')) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      if (st == 'waiting')
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _updateStatus(id, 'notified'),
                          icon: const Icon(
                            Icons.notifications_active_outlined,
                            size: 15,
                          ),
                          label: const Text('Notify Slot'),
                        ),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () => _updateStatus(id, 'booked'),
                        icon: const Icon(Icons.check_circle_outline, size: 15),
                        label: const Text('Mark Booked'),
                      ),
                    ],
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

class _WaitlistSummaryStrip extends StatelessWidget {
  const _WaitlistSummaryStrip({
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

class _AddWaitlistSheet extends StatefulWidget {
  const _AddWaitlistSheet({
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
  State<_AddWaitlistSheet> createState() => _AddWaitlistSheetState();
}

class _AddWaitlistSheetState extends State<_AddWaitlistSheet> {
  final _slotCtrl = TextEditingController(text: 'Morning (10AM-1PM)');
  final _notesCtrl = TextEditingController();
  String? _patientId;
  String? _doctorId;
  String _priority = 'normal';
  bool _saving = false;

  static const _slotPresets = [
    'Morning (10AM-1PM)',
    'Afternoon (2PM-5PM)',
    'Evening (5PM-8PM)',
  ];

  @override
  void dispose() {
    _slotCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!widget.isPatient && _patientId == null) {
      Get.snackbar(
        'Patient Required',
        'Please select a patient to add to standby waitlist.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final res = await widget.api.post(
        ApiEndpoints.waitlist,
        data: {
          if (_patientId != null) 'patient_id': int.parse(_patientId!),
          if (_doctorId != null) 'doctor_id': int.parse(_doctorId!),
          'preferred_slot': _slotCtrl.text.trim(),
          'priority': _priority,
          'service_notes': _notesCtrl.text.trim(),
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        if (mounted) Navigator.pop(context, true);
      } else {
        Get.snackbar(
          'Standby Waitlist',
          '${res.data is Map ? res.data['message'] : 'Unable to save entry'}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      Get.snackbar(
        'Standby Waitlist',
        'Network error while saving entry.',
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
                      Icons.hourglass_top_rounded,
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
                          'Join Standby Waitlist',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Prioritize patient for cancelled chair slots',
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
              if (!widget.isPatient) ...[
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
              if (widget.doctors.isNotEmpty) ...[
                DropdownButtonFormField<String?>(
                  initialValue: _doctorId,
                  decoration: const InputDecoration(
                    labelText: 'Preferred Dentist (Optional)',
                  ),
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
                const SizedBox(height: 12),
              ],
              Text(
                'Priority Tier',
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
                  for (final item in const [
                    ('normal', 'Normal'),
                    ('urgent', 'Urgent (Pain)'),
                    ('vip', 'VIP / Member'),
                  ])
                    ChoiceChip(
                      label: Text(item.$2),
                      selected: _priority == item.$1,
                      showCheckmark: false,
                      onSelected: (_) {
                        HapticUtils.selection();
                        setState(() => _priority = item.$1);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in _slotPresets)
                    ActionChip(
                      label: Text(preset, style: const TextStyle(fontSize: 11)),
                      onPressed: () {
                        HapticUtils.selection();
                        setState(() => _slotCtrl.text = preset);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _slotCtrl,
                decoration: const InputDecoration(
                  labelText: 'Preferred Time Slot',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Clinical Notes'),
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
                icon: const Icon(Icons.add_task_rounded),
                label: Text(_saving ? 'Saving…' : 'Add to Waitlist'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
