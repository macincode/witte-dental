import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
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
  final AdminAppointmentController _controller = Get.put(
    AdminAppointmentController(),
  );
  final AuthController _authController = Get.find<AuthController>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() {
    final docId = _authController.isDoctor
        ? _authController.currentUser?.id
        : null;
    return _controller.getAppointmentListData(doctorId: docId);
  }

  @override
  Widget build(BuildContext context) {
    return NetworkAwareWidget(
      child: Scaffold(
        drawer: widget.embedded ? null : const RoleBasedDrawer(),
        bottomNavigationBar: widget.embedded
            ? null
            : AdminBottomNavBar.forCurrentUser(),
        appBar: AppBar(
          leading: widget.embedded && widget.onOpenDrawer != null
              ? IconButton(
                  tooltip: 'Menu',
                  icon: const Icon(Icons.menu),
                  onPressed: widget.onOpenDrawer,
                )
              : null,
          title: const Text('Appointments'),
          actions: [
            const HospitalThemeAction(),
            IconButton(
              icon: const Icon(Icons.list_alt_rounded),
              tooltip: 'Full Appointment List',
              onPressed: () =>
                  Get.toNamed(AppConstants.appointmentListManagement),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _load,
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(20),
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
                      onPressed: () =>
                          AppointmentDialogHelper.showBookingOptions(context),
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
                      onPressed: () =>
                          Get.toNamed(AppConstants.appointmentListManagement),
                      icon: const Icon(Icons.list_rounded, size: 18),
                      label: const Text('View All'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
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
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 1.05,
                      children: [
                        DashboardCard(
                          title: 'Total Appointments',
                          icon: Icons.calendar_month_rounded,
                          count: '${list.length}',
                          onTap: () => Get.toNamed(
                            AppConstants.appointmentListManagement,
                          ),
                        ),
                        DashboardCard(
                          title: 'Completed',
                          icon: Icons.check_circle_rounded,
                          count: '$completedCount',
                          accentColor: AppTheme.successColor,
                          onTap: () => Get.toNamed(
                            AppConstants.appointmentListManagement,
                          ),
                        ),
                        DashboardCard(
                          title: 'Rescheduled',
                          icon: Icons.schedule_rounded,
                          count: '$rescheduledCount',
                          accentColor: AppTheme.warningColor,
                          onTap: () => Get.toNamed(
                            AppConstants.appointmentListManagement,
                          ),
                        ),
                        DashboardCard(
                          title: "Today's Visits",
                          icon: Icons.today_rounded,
                          count: '$todayCount',
                          accentColor: AppTheme.tealAccent,
                          onTap: () => Get.toNamed(
                            AppConstants.appointmentListManagement,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    HospitalSectionHeader(
                      title: 'Recent Appointments',
                      subtitle: 'Tap any appointment to view treatment details',
                      actionLabel: 'View All',
                      onAction: () =>
                          Get.toNamed(AppConstants.appointmentListManagement),
                    ),
                    const SizedBox(height: 10),
                    if (_controller.isLoading.value && list.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (preview.isEmpty)
                      const HospitalEmptyState(
                        icon: Icons.event_busy_outlined,
                        title: 'No appointments scheduled',
                      )
                    else
                      ...preview.map((raw) {
                        final a = Map<String, dynamic>.from(raw as Map);
                        final patientName =
                            '${a['patient_first_name'] ?? ''} ${a['patient_sur_name'] ?? a['patient_surname'] ?? ''}'
                                .trim();
                        final doctorName = formatDoctorName(
                          a['doctor_name'] ?? a['doctor_first_name'],
                        );
                        final treatment = formatTreatmentSummary(a);
                        final date = formatAppointmentDate(
                          a['appointment_date'],
                        );
                        final time = (a['appointment_time'] ?? '')
                            .toString()
                            .trim();
                        final status = (a['appointment_status'] ?? 'Open')
                            .toString();

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              onTap: () =>
                                  AppointmentDialogHelper.showDetailSheet(
                                    context,
                                    a,
                                    _controller,
                                  ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              leading: CircleAvatar(
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: 0.12),
                                child: Icon(
                                  Icons.event_note_rounded,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              title: Text(
                                patientName.isNotEmpty
                                    ? patientName
                                    : (a['appointment_id'] ?? 'Patient')
                                          .toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '$doctorName • $treatment\n$date ${time.isNotEmpty ? '• $time' : ''}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              isThreeLine: true,
                              trailing: HospitalStatusBadge(label: status),
                            ),
                          ),
                        );
                      }),
                  ],
                );
              }),
            ],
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
        if (id > 0 && status.toLowerCase() != 'in progress')
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              controller.updateStatus(id, 'In Progress');
            },
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Start Visit'),
          ),
        if (id > 0 && status.toLowerCase() != 'completed')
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

  static void showBookingOptions(BuildContext context) {
    final apptController = Get.put(AdminAppointmentController());
    final doctorController = Get.put(AdminDoctorController());
    final patientController = Get.put(AdminPatientController());
    if (doctorController.adminDoctorList.isEmpty) {
      doctorController.getDoctorListData();
    }
    if (patientController.adminPatientList.isEmpty) {
      patientController.getPatientListData();
    }

    int? selectedPatientId;
    int? selectedDoctorId;
    final dateController = TextEditingController(
      text: DateTime.now().toIso8601String().split('T').first,
    );
    final timeController = TextEditingController(text: '10:00 AM');
    final treatmentNameController = TextEditingController(
      text: 'General Checkup',
    );
    var submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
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
                children: [
                  Row(
                    children: [
                      Text(
                        'Book Appointment',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Obx(() {
                    final patients = patientController.adminPatientList;
                    return DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: selectedPatientId,
                      decoration: const InputDecoration(labelText: 'Patient *'),
                      items: patients.map((p) {
                        final id = int.tryParse(p['id'].toString()) ?? 0;
                        final name =
                            (p['name'] ??
                                    '${p['first_name'] ?? ''} ${p['surname'] ?? ''}')
                                .toString()
                                .trim();
                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text('$name (${p['phone'] ?? ''})'),
                        );
                      }).toList(),
                      onChanged: (v) =>
                          setModalState(() => selectedPatientId = v),
                    );
                  }),
                  const SizedBox(height: 10),
                  Obx(() {
                    final doctors = doctorController.adminDoctorList;
                    return DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: selectedDoctorId,
                      decoration: const InputDecoration(labelText: 'Doctor *'),
                      items: doctors.map((d) {
                        final id = int.tryParse(d['id'].toString()) ?? 0;
                        final name = formatDoctorName(
                          d['name'] ??
                              '${d['first_name'] ?? ''} ${d['surname'] ?? ''}',
                        );
                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text(name),
                        );
                      }).toList(),
                      onChanged: (v) =>
                          setModalState(() => selectedDoctorId = v),
                    );
                  }),
                  const SizedBox(height: 10),
                  TextField(
                    controller: treatmentNameController,
                    decoration: const InputDecoration(
                      labelText: 'Treatment / Reason',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: dateController,
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'Date (YYYY-MM-DD)',
                            suffixIcon: Icon(
                              Icons.calendar_today_rounded,
                              size: 18,
                            ),
                          ),
                          onTap: () async {
                            final initial =
                                DateTime.tryParse(dateController.text.trim()) ??
                                DateTime.now();
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: initial,
                              firstDate: DateTime.now().subtract(
                                const Duration(days: 30),
                              ),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365),
                              ),
                            );
                            if (picked != null) {
                              setModalState(() {
                                dateController.text =
                                    '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: timeController,
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'Time *',
                            suffixIcon: Icon(
                              Icons.access_time_rounded,
                              size: 18,
                            ),
                          ),
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: ctx,
                              initialTime: const TimeOfDay(hour: 10, minute: 0),
                            );
                            if (picked != null && ctx.mounted) {
                              setModalState(() {
                                timeController.text = picked.format(ctx);
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: submitting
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
                              setModalState(() => submitting = true);
                              final uniqueRef =
                                  Random().nextInt(900000000) + 100000000;
                              final auth = Get.isRegistered<AuthController>()
                                  ? Get.find<AuthController>()
                                  : null;
                              final dateStr = dateController.text.trim();
                              final formattedDate = dateStr.contains(' ')
                                  ? dateStr
                                  : '$dateStr 10:00:00';
                              final ok = await apptController
                                  .addAppointmentData({
                                    'patient_id': selectedPatientId,
                                    'doctor_id': selectedDoctorId,
                                    'treatment_id': '$uniqueRef',
                                    'service_id': uniqueRef,
                                    'hospital_id': auth?.activeHospitalId ?? 1,
                                    'treatment_name':
                                        treatmentNameController.text
                                            .trim()
                                            .isNotEmpty
                                        ? treatmentNameController.text.trim()
                                        : 'General Checkup',
                                    'appointment_date': formattedDate,
                                    'appointment_time': timeController.text
                                        .trim(),
                                    'appointment_status': 'Open',
                                  });
                              if (ok && ctx.mounted) {
                                Navigator.pop(ctx);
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
                          : const Text('Confirm Booking'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
