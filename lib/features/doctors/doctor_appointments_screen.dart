import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/services/dio_service.dart';
import '../../core/utils/treatment_formatter.dart';
import '../admin/presentation/pages/admin_patient_detail_screen.dart';
import '../auth/presentation/controllers/auth_controller.dart';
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
  List<Map<String, dynamic>> _appointments = [];

  @override
  void initState() {
    super.initState();
    _loadAppointments();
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

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat('EEE, MMM d, yyyy').format(_selectedDate);

    return Scaffold(
      drawer: widget.embedded ? null : const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: widget.embedded
            ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
            : AppLogoDrawerButton.auto(context),
        title: const Text('Doctor Appointments'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month),
            tooltip: 'Select Date',
            onPressed: _pickDate,
          ),
          if (widget.embedded) ...[
            const AppBarNotificationButton(),
            const SizedBox(width: 12),
          ],
          // Preserved Refresh action for reuse:
          // IconButton(
          //   icon: const Icon(Icons.refresh),
          //   onPressed: _loadAppointments,
          // ),
        ],
      ),
      body: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.today),
            title: Text(formattedDate),
            trailing: TextButton(
              onPressed: _pickDate,
              child: const Text('Change Date'),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _loadAppointments,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadAppointments,
                    child: _appointments.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Center(
                                child: Text(
                                  'No appointments scheduled for this date.',
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: _appointments.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final appt = _appointments[index];
                              final patient =
                                  '${appt['patient_first_name'] ?? ''} ${appt['patient_surname'] ?? ''}'
                                      .trim();
                              final procedure =
                                  (appt['treatment_plan'] ??
                                          appt['treatment_procedure'] ??
                                          appt['treatment_method'] ??
                                          formatTreatmentSummary(appt))
                                      .toString();

                              return Card(
                                child: ListTile(
                                  onTap: () => HospitalDetailSheet.show(
                                    context,
                                    title: patient.isNotEmpty
                                        ? patient
                                        : 'Patient #${appt['patient_id'] ?? ''}',
                                    subtitle:
                                        'Appointment ${appt['appointment_id'] ?? ''}',
                                    badge:
                                        (appt['appointment_status'] ??
                                                'Scheduled')
                                            .toString(),
                                    icon: Icons.event_available_rounded,
                                    fields: [
                                      HospitalDetailField(
                                        label: 'Treatment / Procedure',
                                        value: procedure,
                                        icon: Icons.healing_outlined,
                                      ),
                                      HospitalDetailField(
                                        label: 'Appointment Date & Time',
                                        value:
                                            '${formatAppointmentDate(appt['appointment_date'] ?? formattedDate)} • ${appt['appointment_time'] ?? '-'}',
                                        icon: Icons.schedule_rounded,
                                      ),
                                    ],
                                    actions: [
                                      if ((appt['patient_id'] ?? '')
                                          .toString()
                                          .isNotEmpty)
                                        FilledButton.tonalIcon(
                                          onPressed: () {
                                            Navigator.of(context).pop();
                                            Get.to(
                                              () => AdminPatientDetailScreen(
                                                patient: {
                                                  'id': appt['patient_id'],
                                                  'first_name':
                                                      appt['patient_first_name'] ??
                                                      '',
                                                  'surname':
                                                      appt['patient_surname'] ??
                                                      '',
                                                  'name': patient,
                                                  'phone':
                                                      appt['patient_phone'] ??
                                                      appt['phone'] ??
                                                      '',
                                                  'global_patient_id':
                                                      appt['global_patient_id'] ??
                                                      '',
                                                  'patient_reg_no':
                                                      appt['patient_reg_no'] ??
                                                      '',
                                                },
                                              ),
                                            );
                                          },
                                          icon: const Icon(
                                            Icons.biotech_outlined,
                                          ),
                                          label: const Text(
                                            'Tooth Chart & Plan',
                                          ),
                                        ),
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          Navigator.of(context).pop();
                                          _updateStatus(appt, 'In Progress');
                                        },
                                        icon: const Icon(
                                          Icons.play_arrow_rounded,
                                        ),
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
                                  ),
                                  leading: const CircleAvatar(
                                    child: Icon(Icons.schedule),
                                  ),
                                  title: Text(
                                    patient.isNotEmpty
                                        ? patient
                                        : 'Patient #${appt['patient_id'] ?? ''}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '$procedure\nTime: ${appt['appointment_time'] ?? '-'}',
                                  ),
                                  isThreeLine: true,
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (status) =>
                                        _updateStatus(appt, status),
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
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
