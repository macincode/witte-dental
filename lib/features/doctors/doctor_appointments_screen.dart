import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../../core/utils/treatment_formatter.dart';
import '../admin/presentation/pages/admin_patient_detail_screen.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/app_avatar.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../shared/widgets/theme_aware_app_bar.dart';

class DoctorAppointmentsScreen extends StatefulWidget {
  const DoctorAppointmentsScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<DoctorAppointmentsScreen> createState() =>
      _DoctorAppointmentsScreenState();
}

class _DoctorAppointmentsScreenState extends State<DoctorAppointmentsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  DateTime _selectedDate = DateTime.now();
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';
  String _statusFilter = 'All';
  List<Map<String, dynamic>> _appointments = [];

  @override
  void initState() {
    super.initState();
    _loadAppointments();
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  bool get _isSelectedDateToday {
    final now = DateTime.now();
    return _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
  }

  Future<void> _loadAppointments() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final user = _auth.currentUser;
      final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
      final response = await _api.post(
        ApiEndpoints.doctorAppointments,
        data: {'doctor_id': user?.id, 'appointment_date': dateStr},
      );

      final body = response.data;
      var rawList = <dynamic>[];
      if (body is Map && body['data'] is List) {
        rawList = body['data'] as List;
      }

      if (mounted) {
        setState(() {
          _appointments = rawList
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to fetch doctor appointments: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateStatus(
    Map<String, dynamic> appt,
    String newStatus,
  ) async {
    final id = appt['id'];
    if (id == null) return;
    HapticUtils.medium();
    try {
      final response = await _api.put(
        ApiEndpoints.appointmentStatusUpdate,
        data: {'id': id, 'appointment_status': newStatus},
      );
      final ok = response.statusCode != null && response.statusCode! < 300;
      Get.snackbar(
        ok ? 'Updated' : 'Error',
        ok
            ? 'Appointment marked as $newStatus'
            : ApiServices.extractErrorMessage(response.data),
        snackPosition: SnackPosition.BOTTOM,
      );
      if (ok) await _loadAppointments();
    } catch (e) {
      Get.snackbar(
        'Error',
        'Status update failed: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _pickDate() async {
    HapticUtils.selection();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2023),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      await _loadAppointments();
    }
  }

  Future<void> _shiftDate(int deltaDays) async {
    HapticUtils.selection();
    setState(() {
      _selectedDate = _selectedDate.add(Duration(days: deltaDays));
    });
    await _loadAppointments();
  }

  Future<void> _jumpToToday() async {
    HapticUtils.selection();
    setState(() {
      _selectedDate = DateTime.now();
    });
    await _loadAppointments();
  }

  String _patientNameOf(Map<String, dynamic> appt) {
    final patient =
        '${appt['patient_first_name'] ?? ''} ${appt['patient_surname'] ?? ''}'
            .trim();
    if (patient.isNotEmpty) return patient;
    final direct = (appt['patient_name'] ?? '').toString().trim();
    if (direct.isNotEmpty) return direct;
    return 'Patient #${appt['patient_id'] ?? ''}';
  }

  String _procedureOf(Map<String, dynamic> appt) {
    final raw =
        (appt['treatment_plan'] ??
                appt['treatment_procedure'] ??
                appt['treatment_method'] ??
                formatTreatmentSummary(appt))
            .toString()
            .trim();
    return raw.isNotEmpty ? raw : 'General Consultation';
  }

  bool _matchesStatus(Map<String, dynamic> appt, String filter) {
    if (filter == 'All') return true;
    final status = (appt['appointment_status'] ?? 'Scheduled')
        .toString()
        .toLowerCase();
    switch (filter) {
      case 'In Progress':
        return status.contains('progress') || status.contains('chair');
      case 'Completed':
        return status.contains('complete');
      case 'Scheduled':
        return !status.contains('progress') &&
            !status.contains('chair') &&
            !status.contains('complete') &&
            !status.contains('cancel');
      default:
        return true;
    }
  }

  List<Map<String, dynamic>> get _filteredAppointments {
    final q = _searchQuery.trim().toLowerCase();
    return _appointments.where((appt) {
      if (!_matchesStatus(appt, _statusFilter)) return false;
      if (q.isEmpty) return true;
      final name = _patientNameOf(appt).toLowerCase();
      final proc = _procedureOf(appt).toLowerCase();
      final aptId = (appt['appointment_id'] ?? '').toString().toLowerCase();
      final time = (appt['appointment_time'] ?? '').toString().toLowerCase();
      return name.contains(q) ||
          proc.contains(q) ||
          aptId.contains(q) ||
          time.contains(q);
    }).toList();
  }

  ({String primary, String secondary}) _splitTimeLabel(String rawTime) {
    final clean = rawTime.trim();
    if (clean.isEmpty || clean == '-') {
      return (primary: '--:--', secondary: 'SLOT');
    }
    final upper = clean.toUpperCase();
    if (upper.endsWith('AM') || upper.endsWith('PM')) {
      final parts = upper.split(RegExp(r'\s+'));
      if (parts.length >= 2) {
        return (primary: parts.first, secondary: parts.last);
      }
    }
    final hhmm = clean.length >= 5 ? clean.substring(0, 5) : clean;
    return (primary: hhmm, secondary: 'TIME');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final containerHigh = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.55);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final formattedDate = DateFormat('EEE, MMM d, yyyy').format(_selectedDate);
    final filtered = _filteredAppointments;
    final scheduledCount = _appointments
        .where((a) => _matchesStatus(a, 'Scheduled'))
        .length;
    final inProgressCount = _appointments
        .where((a) => _matchesStatus(a, 'In Progress'))
        .length;
    final completedCount = _appointments
        .where((a) => _matchesStatus(a, 'Completed'))
        .length;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: widget.embedded ? null : RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: widget.embedded
            ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
            : AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Doctor Appointments',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              _isSelectedDateToday ? 'Today • $formattedDate' : formattedDate,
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
            icon: Icons.calendar_month_rounded,
            tooltip: 'Select Date',
            onPressed: _pickDate,
          ),
          if (widget.embedded) ...[
            const SizedBox(width: 8),
            const AppBarNotificationButton(),
          ],
          // Preserved Refresh action for reuse:
          // IconButton(
          //   icon: const Icon(Icons.refresh),
          //   onPressed: _loadAppointments,
          // ),
          const SizedBox(width: 12),
        ],
      ),
      body: RefreshIndicator(
        color: scheme.primary,
        onRefresh: _loadAppointments,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          children: [
            _buildDateNavigator(
              context,
              formattedDate: formattedDate,
              cardColor: cardColor,
              containerHigh: containerHigh,
              borderColor: borderColor,
              isDark: isDark,
            ),
            const SizedBox(height: 12),
            _buildSummaryRow(
              context,
              total: _appointments.length,
              scheduled: scheduledCount,
              inProgress: inProgressCount,
              completed: completedCount,
              cardColor: cardColor,
              borderColor: borderColor,
            ),
            const SizedBox(height: 12),
            HospitalSearchField(
              hintText: 'Search patient, procedure, or time...',
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    [
                      ('All', _appointments.length),
                      ('Scheduled', scheduledCount),
                      ('In Progress', inProgressCount),
                      ('Completed', completedCount),
                    ].map((entry) {
                      final label = entry.$1;
                      final count = entry.$2;
                      final selected = _statusFilter == label;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          selected: selected,
                          showCheckmark: false,
                          backgroundColor: containerHigh,
                          selectedColor: scheme.primary.withValues(alpha: 0.14),
                          side: BorderSide(
                            color: selected
                                ? scheme.primary.withValues(alpha: 0.45)
                                : borderColor,
                          ),
                          labelStyle: TextStyle(
                            color: selected ? scheme.primary : scheme.onSurface,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            fontSize: 12.5,
                          ),
                          label: Text('$label ($count)'),
                          onSelected: (_) {
                            HapticUtils.selection();
                            setState(() => _statusFilter = label);
                          },
                        ),
                      );
                    }).toList(),
              ),
            ),
            const SizedBox(height: 14),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppTheme.errorColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.error_outline_rounded,
                        color: AppTheme.errorColor,
                        size: 26,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _loadAppointments,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 28,
                ),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    HospitalEmptyState(
                      icon: Icons.event_busy_rounded,
                      title: _appointments.isEmpty
                          ? 'No appointments scheduled for this date.'
                          : 'No matching appointments found',
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(
                            Icons.calendar_month_rounded,
                            size: 16,
                          ),
                          label: const Text('Change Date'),
                        ),
                        if (!_isSelectedDateToday)
                          FilledButton.tonalIcon(
                            onPressed: _jumpToToday,
                            icon: const Icon(Icons.today_rounded, size: 16),
                            label: const Text('Today'),
                          ),
                      ],
                    ),
                  ],
                ),
              )
            else ...[
              HospitalSectionHeader(
                title: 'Consultation Queue',
                subtitle:
                    '${filtered.length} ${filtered.length == 1 ? 'visit' : 'visits'} • Tap for clinical chart & actions',
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < filtered.length; i++) ...[
                _buildAppointmentCard(
                  context,
                  appt: filtered[i],
                  formattedDate: formattedDate,
                  cardColor: cardColor,
                  containerHigh: containerHigh,
                  borderColor: borderColor,
                  isDark: isDark,
                ),
                if (i < filtered.length - 1) const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDateNavigator(
    BuildContext context, {
    required String formattedDate,
    required Color cardColor,
    required Color containerHigh,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous Day',
            onPressed: () => _shiftDate(-1),
            style: IconButton.styleFrom(
              backgroundColor: containerHigh,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.chevron_left_rounded, size: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _pickDate,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.today_rounded,
                          size: 16,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            formattedDate,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isSelectedDateToday
                          ? 'Today’s clinical schedule • Tap to pick date'
                          : 'Tap to change date',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!_isSelectedDateToday) ...[
            TextButton(
              onPressed: _jumpToToday,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text(
                'Today',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Next Day',
            onPressed: () => _shiftDate(1),
            style: IconButton.styleFrom(
              backgroundColor: containerHigh,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.chevron_right_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(
    BuildContext context, {
    required int total,
    required int scheduled,
    required int inProgress,
    required int completed,
    required Color cardColor,
    required Color borderColor,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final stats = [
      ('Total', total, scheme.primary),
      ('Waiting', scheduled, AppTheme.tealAccent),
      ('In Chair', inProgress, AppTheme.warningColor),
      ('Done', completed, AppTheme.successColor),
    ];

    return Row(
      children: [
        for (var i = 0; i < stats.length; i++) ...[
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
                    '${stats[i].$2}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: stats[i].$3,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    stats[i].$1,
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

  Widget _buildAppointmentCard(
    BuildContext context, {
    required Map<String, dynamic> appt,
    required String formattedDate,
    required Color cardColor,
    required Color containerHigh,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final patient = _patientNameOf(appt);
    final procedure = _procedureOf(appt);
    final status = (appt['appointment_status'] ?? 'Scheduled').toString();
    final timeRaw = (appt['appointment_time'] ?? '-').toString();
    final timeBadge = _splitTimeLabel(timeRaw);
    final aptCode = (appt['appointment_id'] ?? '').toString().trim();
    final hasPatientId = (appt['patient_id'] ?? '').toString().isNotEmpty;

    void openVisitDetail() {
      HospitalDetailSheet.show(
        context,
        title: patient,
        subtitle: aptCode.isNotEmpty
            ? 'Appointment $aptCode'
            : 'Scheduled Consultation',
        badge: status,
        icon: Icons.event_available_rounded,
        imageUrl: (appt['image'] ?? appt['patient_image'])?.toString(),
        fields: [
          HospitalDetailField(
            label: 'Treatment / Procedure',
            value: procedure,
            icon: Icons.healing_outlined,
          ),
          HospitalDetailField(
            label: 'Appointment Date & Time',
            value:
                '${formatAppointmentDate(appt['appointment_date'] ?? formattedDate)} • $timeRaw',
            icon: Icons.schedule_rounded,
          ),
          if ((appt['global_patient_id'] ?? '').toString().trim().isNotEmpty)
            HospitalDetailField(
              label: 'UHID',
              value: appt['global_patient_id'].toString(),
              icon: Icons.badge_outlined,
            ),
          if ((appt['patient_phone'] ?? appt['phone'] ?? '')
              .toString()
              .trim()
              .isNotEmpty)
            HospitalDetailField(
              label: 'Phone',
              value: (appt['patient_phone'] ?? appt['phone']).toString(),
              icon: Icons.phone_outlined,
            ),
        ],
        actions: [
          if (hasPatientId)
            FilledButton.tonalIcon(
              onPressed: () {
                Navigator.of(context).pop();
                Get.to(
                  () => AdminPatientDetailScreen(
                    patient: {
                      'id': appt['patient_id'],
                      'first_name': appt['patient_first_name'] ?? '',
                      'surname': appt['patient_surname'] ?? '',
                      'name': patient,
                      'phone': appt['patient_phone'] ?? appt['phone'] ?? '',
                      'global_patient_id': appt['global_patient_id'] ?? '',
                      'patient_reg_no': appt['patient_reg_no'] ?? '',
                      'image': appt['image'] ?? appt['patient_image'] ?? '',
                    },
                  ),
                );
              },
              icon: const Icon(Icons.biotech_outlined),
              label: const Text('Tooth Chart & Plan'),
            ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              _updateStatus(appt, 'In Progress');
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('In Progress'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              _updateStatus(appt, 'Completed');
            },
            icon: const Icon(Icons.check_rounded),
            label: const Text('Mark Completed'),
          ),
        ],
      );
    }

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: openVisitDetail,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: isDark ? 0.16 : 0.08),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.24),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      timeBadge.primary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timeBadge.secondary,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        fontSize: 9.5,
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
                        AppAvatar(
                          imageUrl: (appt['image'] ?? appt['patient_image'])
                              ?.toString(),
                          name: patient,
                          size: 28,
                          enablePreview: true,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            patient,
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
                      aptCode.isNotEmpty ? '$procedure • $aptCode' : procedure,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Update Visit Status',
                onSelected: (next) => _updateStatus(appt, next),
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'In Progress',
                    child: Text('Mark In Progress'),
                  ),
                  PopupMenuItem(
                    value: 'Completed',
                    child: Text('Mark Completed'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
