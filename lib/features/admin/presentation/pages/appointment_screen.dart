import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/core/utils/treatment_formatter.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_appointment_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_doctor_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_patient_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_patient_detail_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/admin_bottom_nav.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

import '../../../shared/widgets/network_aware_widget.dart';

class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AppointmentScreenState extends State<AppointmentScreen> {
  late final AdminAppointmentController _controller =
      Get.isRegistered<AdminAppointmentController>()
      ? Get.find<AdminAppointmentController>()
      : Get.put(AdminAppointmentController());
  final AuthController _authController = Get.find<AuthController>();

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() {
    final docId = _authController.isDoctor
        ? _authController.currentUser?.id
        : null;
    return _controller.getAppointmentListData(doctorId: docId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);

    return NetworkAwareWidget(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        drawer: widget.embedded ? null : const RoleBasedDrawer(),
        bottomNavigationBar: widget.embedded
            ? null
            : AdminBottomNavBar.forCurrentUser(),
        appBar: AppBar(
          backgroundColor: pureDark
              ? AppTheme.pureDarkSurfaceColor
              : scheme.surface,
          leadingWidth: AppLogoDrawerButton.barLeadingWidth,
          titleSpacing: AppLogoDrawerButton.barTitleSpacing,
          leading: widget.embedded
              ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
              : AppLogoDrawerButton.auto(context),
          title: const Text('Appointments'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(
              height: 1,
              thickness: 0.8,
              color:
                  (pureDark
                          ? AppTheme.pureDarkBorderColor
                          : scheme.outlineVariant)
                      .withValues(alpha: 0.65),
            ),
          ),
          actions: [
            AppBarActionButton(
              icon: Icons.list_alt_rounded,
              tooltip: 'Full Appointment List',
              isAccent: true,
              onPressed: () {
                HapticUtils.light();
                Get.toNamed(AppConstants.appointmentListManagement);
              },
            ),
            const SizedBox(width: 8),
            const AppBarNotificationButton(),
            // Preserved Refresh action for reuse:
            // AppBarActionButton(
            //   icon: Icons.refresh_rounded,
            //   tooltip: 'Refresh',
            //   onPressed: () {
            //     HapticUtils.light();
            //     _load();
            //   },
            // ),
            const SizedBox(width: 12),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          color: scheme.primary,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              DashboardCard.buildHeaderCard(
                context,
                'Appointments Management',
                'Monitor schedules, clinical procedures, and visit status',
                actionButton: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        HapticUtils.light();
                        AppointmentDialogHelper.showBookingOptions(context);
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Book Appointment'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: () {
                        HapticUtils.light();
                        Get.toNamed(AppConstants.appointmentListManagement);
                      },
                      icon: const Icon(Icons.list_rounded, size: 18),
                      label: const Text('View All'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Obx(() {
                final list = _controller.adminAppointmentList;
                final today = DateTime.now().toIso8601String().split('T').first;
                final completedCount = list
                    .where(
                      (a) =>
                          (a['appointment_status'] ?? '')
                              .toString()
                              .toLowerCase() ==
                          'completed',
                    )
                    .length;
                final rescheduledCount = list
                    .where(
                      (a) =>
                          (a['appointment_status'] ?? '')
                              .toString()
                              .toLowerCase() ==
                          'rescheduled',
                    )
                    .length;
                final todayCount = list
                    .where(
                      (a) => (a['appointment_date'] ?? '')
                          .toString()
                          .startsWith(today),
                    )
                    .length;
                final preview = list.take(5).toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DashboardCard.buildCountGrid([
                      DashboardCard(
                        title: 'Total Appointments',
                        icon: Icons.calendar_month_rounded,
                        count: '${list.length}',
                        onTap: () => Get.toNamed(
                          AppConstants.appointmentListManagement,
                          arguments: const {'statusFilter': 'All'},
                        ),
                      ),
                      DashboardCard(
                        title: 'Completed',
                        icon: Icons.check_circle_rounded,
                        count: '$completedCount',
                        accentColor: AppTheme.successColor,
                        onTap: () => Get.toNamed(
                          AppConstants.appointmentListManagement,
                          arguments: const {'statusFilter': 'Completed'},
                        ),
                      ),
                      DashboardCard(
                        title: 'Rescheduled',
                        icon: Icons.schedule_rounded,
                        count: '$rescheduledCount',
                        accentColor: AppTheme.warningColor,
                        onTap: () => Get.toNamed(
                          AppConstants.appointmentListManagement,
                          arguments: const {'statusFilter': 'Rescheduled'},
                        ),
                      ),
                      DashboardCard(
                        title: "Today's Visits",
                        icon: Icons.today_rounded,
                        count: '$todayCount',
                        accentColor: AppTheme.tealAccent,
                        onTap: () => Get.toNamed(
                          AppConstants.appointmentListManagement,
                          arguments: const {'statusFilter': 'Today'},
                        ),
                      ),
                    ]),
                    const SizedBox(height: 20),
                    HospitalSectionHeader(
                      title: 'Recent Appointments',
                      subtitle:
                          'Tap any visit to view treatment & status actions',
                      actionLabel: 'View All',
                      onAction: () =>
                          Get.toNamed(AppConstants.appointmentListManagement),
                    ),
                    const SizedBox(height: 10),
                    if (_controller.isLoading.value && list.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (preview.isEmpty)
                      const HospitalEmptyState(
                        icon: Icons.event_busy_outlined,
                        title: 'No appointments scheduled',
                        subtitle: 'Book a visit to start tracking schedules.',
                      )
                    else
                      ...preview.map(
                        (raw) => _buildRecentAppointmentCard(
                          context,
                          Map<String, dynamic>.from(raw as Map),
                          isDark: isDark,
                          pureDark: pureDark,
                        ),
                      ),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentAppointmentCard(
    BuildContext context,
    Map<String, dynamic> a, {
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final patientName =
        '${a['patient_first_name'] ?? ''} ${a['patient_sur_name'] ?? a['patient_surname'] ?? ''}'
            .trim();
    final apptCode = (a['appointment_id'] ?? a['id'] ?? '').toString();
    final doctorName = formatDoctorName(
      a['doctor_name'] ?? a['doctor_first_name'],
    );
    final treatment = formatTreatmentSummary(a);
    final date = formatAppointmentDate(a['appointment_date']);
    final time = (a['appointment_time'] ?? '').toString().trim();
    final status = (a['appointment_status'] ?? 'Open').toString();
    final statusTone = AppTheme.statusColor(status);
    final displayTitle = patientName.isNotEmpty
        ? patientName
        : (apptCode.isNotEmpty ? apptCode : 'Patient');
    final initial = displayTitle.substring(0, 1).toUpperCase();
    final scheduleLabel = [date, time].where((s) => s.isNotEmpty).join(' • ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.light();
            AppointmentDialogHelper.showDetailSheet(context, a, _controller);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: pureDark
                    ? AppTheme.pureDarkBorderColor
                    : scheme.outlineVariant,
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
                        color: statusTone.withValues(
                          alpha: isDark ? 0.18 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initial,
                        style: TextStyle(
                          color: isDark
                              ? Color.lerp(statusTone, Colors.white, 0.25)
                              : statusTone,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          if (apptCode.isNotEmpty) ...[
                            const SizedBox(height: 1),
                            Text(
                              'ID: $apptCode',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    HospitalStatusBadge(label: status),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: pureDark
                        ? AppTheme.pureDarkBackgroundColor
                        : scheme.surfaceContainerHighest.withValues(
                            alpha: isDark ? 0.5 : 0.45,
                          ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.medical_services_outlined,
                            size: 13.5,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              doctorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (scheduleLabel.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Icon(
                              Icons.schedule_rounded,
                              size: 13,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              scheduleLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (treatment.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.healing_outlined,
                              size: 13.5,
                              color: AppTheme.tealAccent,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                treatment,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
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
    );
  }
}

class AppointmentDialogHelper {
  static void showDetailSheet(
    BuildContext context,
    Map<String, dynamic> appt,
    AdminAppointmentController controller,
  ) {
    final patientName =
        '${appt['patient_first_name'] ?? ''} ${appt['patient_sur_name'] ?? appt['patient_surname'] ?? ''}'
            .trim();
    final doctorName = formatDoctorName(
      appt['doctor_name'] ?? appt['doctor_first_name'],
    );
    final apptCode = (appt['appointment_id'] ?? appt['id'] ?? '').toString();
    final status = (appt['appointment_status'] ?? 'Open').toString();
    final date = formatAppointmentDate(appt['appointment_date']);
    final time = (appt['appointment_time'] ?? '').toString().trim();
    final treatment = formatTreatmentSummary(appt);
    final uhid = (appt['global_patient_id'] ?? appt['patient_reg_no'] ?? '')
        .toString();
    final id = int.tryParse(appt['id']?.toString() ?? '') ?? 0;

    HospitalDetailSheet.show(
      context,
      title: patientName.isNotEmpty ? patientName : 'Appointment $apptCode',
      subtitle: 'ID: $apptCode${uhid.isNotEmpty ? ' • $uhid' : ''}',
      badge: status,
      icon: Icons.event_available_rounded,
      fields: [
        HospitalDetailField(
          label: 'Attending Doctor',
          value: doctorName,
          icon: Icons.medical_services_outlined,
        ),
        HospitalDetailField(
          label: 'Treatment / Clinical Plan',
          value: treatment,
          icon: Icons.healing_outlined,
        ),
        HospitalDetailField(
          label: 'Scheduled Date & Time',
          value: [date, time].where((s) => s.isNotEmpty).join(' • '),
          icon: Icons.schedule_rounded,
        ),
        if ((appt['inprogress_date'] ?? '').toString().isNotEmpty)
          HospitalDetailField(
            label: 'Started On',
            value: appt['inprogress_date'].toString(),
            icon: Icons.play_circle_outline_rounded,
          ),
        if ((appt['complete_date'] ?? '').toString().isNotEmpty)
          HospitalDetailField(
            label: 'Completed On',
            value: appt['complete_date'].toString(),
            icon: Icons.check_circle_outline_rounded,
          ),
      ],
      actions: [
        if ((appt['patient_id'] ?? '').toString().isNotEmpty)
          FilledButton.tonalIcon(
            onPressed: () {
              Navigator.of(context).pop();
              Get.to(
                () => AdminPatientDetailScreen(
                  patient: {
                    'id': appt['patient_id'],
                    'first_name': appt['patient_first_name'] ?? '',
                    'surname':
                        appt['patient_sur_name'] ??
                        appt['patient_surname'] ??
                        '',
                    'name': patientName,
                    'phone': appt['patient_phone'] ?? appt['phone'] ?? '',
                    'global_patient_id': appt['global_patient_id'] ?? '',
                    'patient_reg_no': appt['patient_reg_no'] ?? '',
                  },
                ),
              );
            },
            icon: const Icon(Icons.biotech_outlined, size: 18),
            label: const Text('Tooth Chart & Plan'),
          ),
        if (id > 0 && status.toLowerCase() == 'open')
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              showRescheduleSheet(context, appt, controller);
            },
            icon: const Icon(Icons.update_rounded, size: 18),
            label: const Text('Reschedule'),
          ),
        if (id > 0 &&
            (appt['service_id'] ?? 0).toString() == '0' &&
            ['open', 'next'].contains(status.toLowerCase()))
          OutlinedButton.icon(
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Cancel appointment?'),
                  content: const Text(
                    'This will mark the general appointment as cancelled. '
                    'Appointments with a payment recorded or payment in progress '
                    'must be resolved first.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: const Text('Keep appointment'),
                    ),
                    FilledButton.tonal(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: const Text('Cancel appointment'),
                    ),
                  ],
                ),
              );
              if (confirmed != true) return;
              if (context.mounted) Navigator.of(context).pop();
              await controller.updateStatus(id, 'Cancel');
            },
            icon: const Icon(Icons.event_busy_rounded, size: 18),
            label: const Text('Cancel Appointment'),
          ),
        if (id > 0 && ['open', 'next'].contains(status.toLowerCase()))
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              controller.updateStatus(id, 'In Progress');
            },
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Start Visit'),
          ),
        if (id > 0 &&
            ['inprogress', 'in progress'].contains(status.toLowerCase()))
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              controller.updateStatus(id, 'Completed');
            },
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Mark Completed'),
          ),
      ],
    );
  }

  static TimeOfDay _parseAppointmentTime(dynamic timeStr, dynamic dateStr) {
    final raw = (timeStr ?? '').toString().trim();
    final match12 = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(am|pm)$',
      caseSensitive: false,
    ).firstMatch(raw);
    if (match12 != null) {
      var h = int.tryParse(match12.group(1) ?? '10') ?? 10;
      final m = int.tryParse(match12.group(2) ?? '0') ?? 0;
      final mer = (match12.group(3) ?? 'am').toLowerCase();
      if (mer == 'pm' && h < 12) h += 12;
      if (mer == 'am' && h == 12) h = 0;
      return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
    }
    final parts = (dateStr ?? '').toString().split(' ');
    if (parts.length > 1) {
      final hm = parts[1].split(':');
      if (hm.length >= 2) {
        final h = int.tryParse(hm[0]) ?? 10;
        final m = int.tryParse(hm[1]) ?? 0;
        return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
      }
    }
    return const TimeOfDay(hour: 10, minute: 0);
  }

  static void showRescheduleSheet(
    BuildContext context,
    Map<String, dynamic> appt,
    AdminAppointmentController controller,
  ) {
    final id = int.tryParse(appt['id']?.toString() ?? '') ?? 0;
    if (id <= 0) return;

    final doctorController = Get.put(AdminDoctorController());
    if (doctorController.adminDoctorList.isEmpty) {
      unawaited(doctorController.getDoctorListData());
    }

    final parsedDate = DateTime.tryParse(
      formatAppointmentDate(appt['appointment_date']),
    );
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var selectedDate = parsedDate != null && !parsedDate.isBefore(today)
        ? parsedDate
        : today;
    var selectedTime = _parseAppointmentTime(
      appt['appointment_time'],
      appt['appointment_date'],
    );
    var selectedDoctorId = int.tryParse(appt['doctor_id']?.toString() ?? '');
    var submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reschedule Appointment',
                  style: Theme.of(ctx).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Obx(() {
                  final doctors = doctorController.adminDoctorList
                      .where(
                        (d) =>
                            d is Map &&
                            (d['status'] == null || '${d['status']}' == '1'),
                      )
                      .toList();
                  if (doctors.isEmpty) return const SizedBox.shrink();
                  final validDoc =
                      doctors.any(
                        (d) => int.tryParse('${d['id']}') == selectedDoctorId,
                      )
                      ? selectedDoctorId
                      : null;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: validDoc,
                      decoration: const InputDecoration(labelText: 'Doctor *'),
                      items: doctors.map((d) {
                        final dId = int.tryParse('${d['id']}') ?? 0;
                        final dName = formatDoctorName(
                          d['name'] ??
                              '${d['first_name'] ?? ''} ${d['surname'] ?? ''}',
                        );
                        final locked = d['bookable'] == false;
                        return DropdownMenuItem<int>(
                          value: dId,
                          enabled: !locked,
                          child: Text(
                            '$dName${locked ? ' — [Locked]' : ''}',
                            overflow: TextOverflow.ellipsis,
                            style: locked
                                ? TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  )
                                : null,
                          ),
                        );
                      }).toList(),
                      onChanged: (v) =>
                          setModalState(() => selectedDoctorId = v),
                    ),
                  );
                }),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                          );
                          if (picked != null) {
                            setModalState(() => selectedDate = picked);
                          }
                        },
                        icon: const Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                        ),
                        label: Text(
                          '${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: selectedTime,
                          );
                          if (picked != null) {
                            setModalState(() => selectedTime = picked);
                          }
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 18),
                        label: Text(selectedTime.format(ctx)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: submitting
                        ? null
                        : () async {
                            if (selectedDoctorId == null) {
                              Get.snackbar(
                                'Validation',
                                'Please select a doctor',
                                snackPosition: SnackPosition.BOTTOM,
                              );
                              return;
                            }
                            setModalState(() => submitting = true);
                            final dateStr =
                                '${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}';
                            final hhmm =
                                '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}';
                            final hour12 = selectedTime.hourOfPeriod == 0
                                ? 12
                                : selectedTime.hourOfPeriod;
                            final period = selectedTime.period == DayPeriod.am
                                ? 'am'
                                : 'pm';
                            final time12 =
                                '$hour12:${selectedTime.minute.toString().padLeft(2, '0')} $period';

                            final ok = await controller
                                .rescheduleAppointmentData({
                                  'id': id,
                                  'appointment_id': id,
                                  'doctor_id': selectedDoctorId,
                                  'patient_id': appt['patient_id'],
                                  'treatment_id': appt['treatment_id'] ?? '0',
                                  'service_id': appt['service_id'] ?? 0,
                                  'appointment_date': '$dateStr $hhmm:00',
                                  'appointment_time': time12,
                                });
                            if (ok && ctx.mounted) {
                              Navigator.of(ctx).pop();
                            } else if (ctx.mounted) {
                              setModalState(() => submitting = false);
                            }
                          },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(
                      submitting ? 'Rescheduling...' : 'Save Reschedule',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static void showBookingOptions(BuildContext context) {
    final apptController = Get.put(AdminAppointmentController());
    final doctorController = Get.put(AdminDoctorController());
    final patientController = Get.put(AdminPatientController());
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;
    final api = Get.isRegistered<ApiServices>()
        ? Get.find<ApiServices>()
        : ApiServices();

    // Always reload for active branch so branch switches never show stale lists
    unawaited(doctorController.getDoctorListData());
    unawaited(patientController.getPatientListData());

    int? selectedPatientId;
    Map<String, dynamic>? selectedPatientMap;
    int? selectedDoctorId;
    Map<String, dynamic>? doctorSchedule;
    String? scheduleWarning;
    final patientSearchController = TextEditingController();
    var patientSearchQuery = '';
    var selectedDate = DateTime.now();
    final nextHour = DateTime.now().add(const Duration(hours: 1));
    var selectedTime = TimeOfDay(hour: nextHour.hour.clamp(9, 19), minute: 0);
    var selectedAppointmentType = 'Consultation';
    const appointmentTypes = [
      'Consultation',
      'Dental Check-up',
      'Scaling & Cleaning',
      'Toothache / Emergency',
      'Follow-up',
    ];
    var submitting = false;

    String? validateSlot(
      DateTime date,
      TimeOfDay time,
      Map<String, dynamic>? sched,
    ) {
      final now = DateTime.now();
      final isToday = DateUtils.isSameDay(date, now);
      final selectedMin = time.hour * 60 + time.minute;
      final nowMin = now.hour * 60 + now.minute;
      if (isToday && selectedMin < nowMin) {
        return 'Please select a future time for today.';
      }
      if (sched == null) return null;

      final dateStr = DateFormat('yyyy-MM-dd').format(date);
      final leaves = sched['leaves'];
      if (leaves is List) {
        for (final l in leaves.whereType<Map>()) {
          if (l['date']?.toString() == dateStr) {
            return 'Doctor is on leave on $dateStr (${l['reason'] ?? 'Unavailable'}).';
          }
        }
      }

      final dayName = DateFormat('EEEE').format(date);
      final weekly = sched['schedule'];
      if (weekly is Map && weekly[dayName] is Map) {
        final daySched = Map<String, dynamic>.from(weekly[dayName] as Map);
        if (daySched['isWorking'] == false) {
          return 'Doctor is not available on ${dayName}s.';
        }
        final hhmm =
            '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
        final start = (daySched['startTime'] ?? '').toString();
        final end = (daySched['endTime'] ?? '').toString();
        if (start.isNotEmpty &&
            end.isNotEmpty &&
            (hhmm.compareTo(start) < 0 || hhmm.compareTo(end) > 0)) {
          return 'Doctor hours on $dayName are $start – $end.';
        }
        final breaks = daySched['breaks'];
        if (breaks is List) {
          for (final brk in breaks.whereType<Map>()) {
            final bStart = (brk['startTime'] ?? '').toString();
            final bEnd = (brk['endTime'] ?? '').toString();
            if (bStart.isNotEmpty &&
                bEnd.isNotEmpty &&
                hhmm.compareTo(bStart) >= 0 &&
                hhmm.compareTo(bEnd) <= 0) {
              return 'Doctor is on break between $bStart and $bEnd.';
            }
          }
        }
      }
      return null;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> refreshSchedule(int docId) async {
            try {
              final res = await api.get(
                ApiEndpoints.doctorSchedule.replaceAll('{id}', '$docId'),
              );
              final body = res.data;
              if (!ctx.mounted) return;
              if (body is Map && body['status'] == true) {
                final sched = Map<String, dynamic>.from(body);
                setModalState(() {
                  doctorSchedule = sched;
                  scheduleWarning = validateSlot(
                    selectedDate,
                    selectedTime,
                    sched,
                  );
                });
              } else {
                setModalState(() {
                  doctorSchedule = null;
                  scheduleWarning = validateSlot(
                    selectedDate,
                    selectedTime,
                    null,
                  );
                });
              }
            } catch (_) {
              if (!ctx.mounted) return;
              setModalState(() {
                doctorSchedule = null;
                scheduleWarning = validateSlot(
                  selectedDate,
                  selectedTime,
                  null,
                );
              });
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Book Consultation Appointment',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(ctx).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Schedule consultation first, then add treatment plan after exam',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(ctx).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: patientSearchController,
                      decoration: const InputDecoration(
                        labelText: 'Search Patient (Name, Mobile, UHID)',
                        prefixIcon: Icon(Icons.search_rounded, size: 18),
                      ),
                      onChanged: (v) =>
                          setModalState(() => patientSearchQuery = v.trim()),
                    ),
                    const SizedBox(height: 10),
                    Obx(() {
                      final allPatients = patientController.adminPatientList;
                      final q = patientSearchQuery.toLowerCase();
                      final filtered = allPatients.where((raw) {
                        if (raw is! Map) return false;
                        if (q.isEmpty) return true;
                        final name =
                            (raw['name'] ??
                                    '${raw['first_name'] ?? ''} ${raw['surname'] ?? ''}')
                                .toString()
                                .toLowerCase();
                        final phone = (raw['phone'] ?? '').toString();
                        final uhid =
                            (raw['global_patient_id'] ??
                                    raw['patient_reg_no'] ??
                                    '')
                                .toString()
                                .toLowerCase();
                        return name.contains(q) ||
                            phone.contains(q) ||
                            uhid.contains(q);
                      }).toList();

                      final effectiveValue =
                          filtered.any(
                            (p) =>
                                int.tryParse('${(p as Map)['id']}') ==
                                selectedPatientId,
                          )
                          ? selectedPatientId
                          : null;

                      return DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: effectiveValue,
                        decoration: const InputDecoration(
                          labelText: 'Patient *',
                        ),
                        items: filtered.map((p) {
                          final map = Map<String, dynamic>.from(p as Map);
                          final id = int.tryParse('${map['id']}') ?? 0;
                          final name =
                              (map['name'] ??
                                      '${map['first_name'] ?? ''} ${map['surname'] ?? ''}')
                                  .toString()
                                  .trim();
                          final uhid =
                              (map['global_patient_id'] ??
                                      map['patient_reg_no'] ??
                                      '')
                                  .toString();
                          final phone = (map['phone'] ?? '').toString();
                          final meta = [
                            if (uhid.isNotEmpty) uhid,
                            if (phone.isNotEmpty) phone,
                          ].join(' • ');
                          return DropdownMenuItem<int>(
                            value: id,
                            child: Text(
                              meta.isNotEmpty ? '$name ($meta)' : name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (v) {
                          final match = allPatients.firstWhereOrNull(
                            (p) => p is Map && int.tryParse('${p['id']}') == v,
                          );
                          setModalState(() {
                            selectedPatientId = v;
                            selectedPatientMap = match is Map
                                ? Map<String, dynamic>.from(match)
                                : null;
                          });
                        },
                      );
                    }),
                    Obx(() {
                      final doctors = doctorController.adminDoctorList
                          .where(
                            (d) =>
                                d is Map &&
                                (d['status'] == null ||
                                    '${d['status']}' == '1'),
                          )
                          .toList();
                      return DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: selectedDoctorId,
                        decoration: const InputDecoration(
                          labelText: 'Doctor *',
                        ),
                        items: doctors.map((d) {
                          final id = int.tryParse(d['id'].toString()) ?? 0;
                          final name = formatDoctorName(
                            d['name'] ??
                                '${d['first_name'] ?? ''} ${d['surname'] ?? ''}',
                          );
                          final locked = d['bookable'] == false;
                          return DropdownMenuItem<int>(
                            value: id,
                            enabled: !locked,
                            child: Text(
                              '$name${locked ? ' — [Locked]' : ''}',
                              overflow: TextOverflow.ellipsis,
                              style: locked
                                  ? TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                    )
                                  : null,
                            ),
                          );
                        }).toList(),
                        onChanged: (v) {
                          setModalState(() {
                            selectedDoctorId = v;
                            doctorSchedule = null;
                          });
                          if (v != null) {
                            refreshSchedule(v);
                          }
                        },
                      );
                    }),
                    if (selectedDoctorId != null)
                      Builder(
                        builder: (context) {
                          final doctor = doctorController.adminDoctorList
                              .firstWhere(
                                (d) =>
                                    int.tryParse('${d['id'] ?? 0}') ==
                                    selectedDoctorId,
                                orElse: () => null,
                              );
                          final fee =
                              int.tryParse(
                                '${doctor?['consultation_fee'] ?? 0}',
                              ) ??
                              0;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              fee > 0 ? 'General consultation fee: ₹$fee' : 'Consultation fee not configured for this doctor. Please configure it in Doctors first.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: fee > 0
                                        ? null
                                        : AppTheme.warningColor,
                                    fontWeight: fee > 0
                                        ? null
                                        : FontWeight.w600,
                                  ),
                            ),
                          );
                        },
                      ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: selectedAppointmentType,
                      decoration: const InputDecoration(
                        labelText: 'Visit Type / Consultation Reason',
                      ),
                      items: appointmentTypes
                          .map(
                            (t) => DropdownMenuItem<String>(
                              value: t,
                              child: Text(t),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setModalState(() => selectedAppointmentType = v);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: selectedDate,
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365),
                                ),
                              );
                              if (picked != null && ctx.mounted) {
                                setModalState(() {
                                  selectedDate = picked;
                                  scheduleWarning = validateSlot(
                                    selectedDate,
                                    selectedTime,
                                    doctorSchedule,
                                  );
                                });
                              }
                            },
                            icon: const Icon(
                              Icons.calendar_today_rounded,
                              size: 18,
                            ),
                            label: Text(
                              DateFormat('dd MMM yyyy').format(selectedDate),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showTimePicker(
                                context: ctx,
                                initialTime: selectedTime,
                              );
                              if (picked != null && ctx.mounted) {
                                setModalState(() {
                                  selectedTime = picked;
                                  scheduleWarning = validateSlot(
                                    selectedDate,
                                    selectedTime,
                                    doctorSchedule,
                                  );
                                });
                              }
                            },
                            icon: const Icon(
                              Icons.access_time_rounded,
                              size: 18,
                            ),
                            label: Text(
                              selectedTime.format(ctx),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (scheduleWarning != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.warningColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.warningColor.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          scheduleWarning!,
                          style: const TextStyle(
                            color: AppTheme.warningColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: submitting || scheduleWarning != null
                            ? null
                            : () async {
                                if (selectedPatientId == null ||
                                    selectedDoctorId == null) {
                                  Get.snackbar(
                                    'Validation',
                                    'Please select both patient and doctor',
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                  return;
                                }
                                final warn = validateSlot(
                                  selectedDate,
                                  selectedTime,
                                  doctorSchedule,
                                );
                                if (warn != null) {
                                  setModalState(() => scheduleWarning = warn);
                                  return;
                                }
                                setModalState(() => submitting = true);
                                final dateStr = DateFormat('yyyy-MM-dd')
                                    .format(selectedDate);
                                final hhmm =
                                    '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}';
                                final time12h = DateFormat('h:mm a')
                                    .format(
                                      DateTime(
                                        2000,
                                        1,
                                        1,
                                        selectedTime.hour,
                                        selectedTime.minute,
                                      ),
                                    )
                                    .toLowerCase();

                                final ok = await apptController
                                    .addAppointmentData({
                                      'patient_id': '$selectedPatientId',
                                      'doctor_id': '$selectedDoctorId',
                                      'treatment_id': '0',
                                      'service_id': 0,
                                      'hospital_id':
                                          auth?.activeHospitalId ?? 1,
                                      'treatment_name': selectedAppointmentType,
                                      'appointment_date': '$dateStr $hhmm:00',
                                      'appointment_time': time12h,
                                      'appointment_status': 'Open',
                                    });
                                if (ok && ctx.mounted) {
                                  final bookedPatient = selectedPatientMap;
                                  Navigator.pop(ctx);
                                  if (bookedPatient != null) {
                                    Get.snackbar(
                                      'Consultation Booked',
                                      'Open Patient Details to map Diagnosis & Treatment Plan after consultation.',
                                      snackPosition: SnackPosition.BOTTOM,
                                      duration: const Duration(seconds: 5),
                                      mainButton: TextButton(
                                        onPressed: () {
                                          Get.closeCurrentSnackbar();
                                          Get.to(
                                            () => AdminPatientDetailScreen(
                                              patient: bookedPatient,
                                            ),
                                          );
                                        },
                                        child: const Text('Open Patient'),
                                      ),
                                    );
                                  }
                                } else if (ctx.mounted) {
                                  setModalState(() => submitting = false);
                                }
                              },
                        child: submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Confirm Consultation Booking'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
