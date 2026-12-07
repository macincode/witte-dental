import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_appointment_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_doctor_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_patient_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';

import '../../../shared/widgets/network_aware_widget.dart';

class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({super.key});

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
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Appointments'),
          actions: [
            IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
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
                'View and manage all appointments',
                actionButton: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Theme.of(context).colorScheme.secondary,
                        Theme.of(context).colorScheme.primary,
                      ],
                      begin: Alignment.bottomLeft,
                      end: Alignment.topRight,
                    ),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        AppointmentDialogHelper.showBookingOptions(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Book Appointment'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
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

                return GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.92,
                  children: [
                    DashboardCard(
                      title: 'Total Appointments',
                      icon: Icons.calendar_month,
                      count: '${list.length}',
                      onTap: () {
                        Get.toNamed(AppConstants.appointmentListManagement);
                      },
                    ),
                    DashboardCard(
                      title: 'Completed',
                      icon: Icons.check_circle,
                      count: '$completedCount',
                      onTap: () {
                        Get.toNamed(AppConstants.appointmentListManagement);
                      },
                    ),
                    DashboardCard(
                      title: 'Rescheduled',
                      icon: Icons.schedule,
                      count: '$rescheduledCount',
                      onTap: () {
                        Get.toNamed(AppConstants.appointmentListManagement);
                      },
                    ),
                    DashboardCard(
                      title: "Today's Appointments",
                      icon: Icons.today,
                      count: '$todayCount',
                      onTap: () {
                        Get.toNamed(AppConstants.appointmentListManagement);
                      },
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
}

class AppointmentDialogHelper {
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
                        style: Theme.of(ctx).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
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
                        final name =
                            (d['name'] ??
                                    '${d['first_name'] ?? ''} ${d['surname'] ?? ''}')
                                .toString()
                                .trim();
                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text('Dr. $name'),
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
                          decoration: const InputDecoration(
                            labelText: 'Date (YYYY-MM-DD)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: timeController,
                          decoration: const InputDecoration(
                            labelText: 'Time (e.g. 10:00 AM)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (selectedPatientId == null ||
                            selectedDoctorId == null) {
                          Get.snackbar(
                            'Validation',
                            'Please select both patient and doctor',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                          return;
                        }
                        final ok = await apptController.addAppointmentData({
                          'patient_id': selectedPatientId,
                          'doctor_id': selectedDoctorId,
                          'treatment_name': treatmentNameController.text.trim(),
                          'appointment_date': dateController.text.trim(),
                          'appointment_time': timeController.text.trim(),
                          'appointment_status': 'Open',
                        });
                        if (ok && ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                      },
                      child: const Text('Confirm Booking'),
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
