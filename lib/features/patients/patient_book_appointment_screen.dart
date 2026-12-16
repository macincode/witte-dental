import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../treatments/data/treatment_workflow_service.dart';

class PatientBookAppointmentScreen extends StatefulWidget {
  const PatientBookAppointmentScreen({super.key});

  @override
  State<PatientBookAppointmentScreen> createState() =>
      _PatientBookAppointmentScreenState();
}

class _PatientBookAppointmentScreenState
    extends State<PatientBookAppointmentScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final TreatmentWorkflowService _treatmentService = TreatmentWorkflowService();

  bool _loadingDoctors = true;
  bool _submitting = false;

  List<Map<String, dynamic>> _doctors = [];
  List<TreatmentMappingEntry> _pendingTreatments = [];
  TreatmentMappingEntry? _selectedTreatment;
  Map<String, dynamic>? _selectedDoctor;
  Map<String, dynamic>? _doctorSchedule;

  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  String _visitReason = 'Consultation';
  int? _selectedPatientMemberId;

  static const _reasons = [
    'Consultation',
    'Dental Check-up',
    'Scaling & Cleaning',
    'Toothache / Emergency',
    'Follow-up',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    final now = DateTime.now().add(const Duration(hours: 1));
    _selectedTime = TimeOfDay(hour: now.hour.clamp(9, 19), minute: 0);

    final selMember = _auth.selectedMember;
    _selectedPatientMemberId =
        int.tryParse('${selMember?['id'] ?? ''}') ?? _auth.currentUser?.id;

    _loadDoctors();
    _loadPendingTreatments();
  }

  Future<void> _loadPendingTreatments() async {
    final pid = _selectedPatientMemberId ?? 0;
    if (pid <= 0) {
      if (mounted) setState(() => _pendingTreatments = const []);
      return;
    }
    try {
      final result = await _treatmentService.fetchPatientMappings(
        patientId: pid,
        globalPatientId:
            (_auth.selectedMember?['global_patient_id'] ??
                    _auth.currentUser?.globalPatientId)
                ?.toString(),
      );
      final waiting = result.entries.where((e) => !e.isBooked).toList();
      if (mounted) {
        setState(() {
          _pendingTreatments = waiting;
          _selectedTreatment = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _pendingTreatments = const []);
    }
  }

  Future<void> _loadDoctors() async {
    setState(() => _loadingDoctors = true);
    try {
      final res = await _api.get(ApiEndpoints.getDoctorList);
      final body = res.data;
      final raw = body is Map && body['data'] is List
          ? body['data'] as List
          : (body is List ? body : const []);
      final active = raw
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .where((d) => d['status'] == null || '${d['status']}' == '1')
          .toList();
      if (mounted) {
        setState(() => _doctors = active);
      }
    } catch (e) {
      Get.snackbar(
        'Could Not Load Doctors',
        '$e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _loadingDoctors = false);
    }
  }

  Future<void> _loadDoctorSchedule(int doctorId) async {
    try {
      final res = await _api.get(
        ApiEndpoints.doctorSchedule.replaceAll('{id}', '$doctorId'),
      );
      final body = res.data;
      if (mounted && body is Map && body['status'] == true) {
        setState(() => _doctorSchedule = Map<String, dynamic>.from(body));
      }
    } catch (_) {
      if (mounted) setState(() => _doctorSchedule = null);
    }
  }

  String? _validateSchedule() {
    final now = DateTime.now();
    final isToday = DateUtils.isSameDay(_selectedDate, now);
    final selectedMinutes = _selectedTime.hour * 60 + _selectedTime.minute;
    final nowMinutes = now.hour * 60 + now.minute;
    if (isToday && selectedMinutes < nowMinutes) {
      return 'Please pick a future time slot for today.';
    }

    final sched = _doctorSchedule;
    if (sched == null) return null;

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final leaves = sched['leaves'];
    if (leaves is List) {
      for (final l in leaves.whereType<Map>()) {
        if (l['date']?.toString() == dateStr) {
          return 'Doctor is on leave on $dateStr (${l['reason'] ?? 'Unavailable'}).';
        }
      }
    }

    final dayName = DateFormat('EEEE').format(_selectedDate);
    final weekly = sched['schedule'];
    if (weekly is Map && weekly[dayName] is Map) {
      final daySched = Map<String, dynamic>.from(weekly[dayName] as Map);
      if (daySched['isWorking'] == false) {
        return 'Selected doctor is not available on ${dayName}s.';
      }
      final hhmm =
          '${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')}';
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
            return 'Doctor is on a break between $bStart and $bEnd.';
          }
        }
      }
    }

    return null;
  }

  Future<void> _submitBooking() async {
    if (_selectedPatientMemberId == null || _selectedPatientMemberId! <= 0) {
      Get.snackbar(
        'Missing Patient Profile',
        'Please select a valid patient profile.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    if (_selectedDoctor == null) {
      Get.snackbar(
        'Doctor Required',
        'Please choose a doctor for your appointment.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    if (_selectedDoctor!['bookable'] == false) {
      Get.snackbar(
        'Credential Lock',
        '${_selectedDoctor!['lock_reason'] ?? 'Selected doctor cannot accept bookings right now.'}',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppTheme.errorColor,
        colorText: Colors.white,
      );
      return;
    }

    final scheduleError = _validateSchedule();
    if (scheduleError != null) {
      Get.snackbar(
        'Unavailable Time Slot',
        scheduleError,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppTheme.warningColor,
        colorText: Colors.white,
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final hhmm =
          '${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')}';
      final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
      final dtFor12h = DateTime(
        2000,
        1,
        1,
        _selectedTime.hour,
        _selectedTime.minute,
      );
      final time12h = DateFormat('h:mm a').format(dtFor12h).toLowerCase();
      final mapped = _selectedTreatment;
      final resolvedReason = mapped != null
          ? '${mapped.problemName}${mapped.methodSummary.isNotEmpty ? ' - ${mapped.methodSummary}' : ''}'
          : _visitReason;

      final res = await _api.post(
        ApiEndpoints.storeAppointment,
        data: {
          'patient_id': '$_selectedPatientMemberId',
          'doctor_id': '${_selectedDoctor!['id']}',
          'appointment_date': '$dateStr $hhmm:00',
          'appointment_time': time12h,
          'treatment_id': mapped?.treatmentId ?? '0',
          'service_id': mapped?.id ?? 0,
          if (mapped != null && mapped.tooth.isNotEmpty)
            'tooth_id': mapped.tooth,
          'treatment_name': resolvedReason,
          'hospital_id': _auth.activeHospitalId ?? 1,
        },
      );

      final body = res.data;
      if (body is Map && body['status'] == true) {
        if (mounted) {
          Get.back(result: true);
        }
        Get.snackbar(
          'Appointment Booked',
          'Your visit with Dr. ${_selectedDoctor!['name'] ?? ''} is scheduled for $dateStr at $time12h.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppTheme.successColor,
          colorText: Colors.white,
        );
      } else {
        throw Exception(ApiServices.extractErrorMessage(body));
      }
    } catch (e) {
      Get.snackbar(
        'Booking Failed',
        '$e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final members = _auth.patientMembers;
    final consultationFee =
        int.tryParse('${_selectedDoctor?['consultation_fee'] ?? 0}') ?? 0;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Book Appointment'),
        actions: const [HospitalThemeAction()],
      ),
      body: _loadingDoctors
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Booking Profile
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Booking For',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        if (members.length > 1)
                          DropdownButtonFormField<int>(
                            isExpanded: true,
                            initialValue: _selectedPatientMemberId,
                            decoration: const InputDecoration(
                              labelText: 'Select Family Member',
                            ),
                            items: members.whereType<Map>().map((m) {
                              final mid = int.tryParse('${m['id'] ?? 0}') ?? 0;
                              final name =
                                  '${m['first_name'] ?? ''} ${m['surname'] ?? ''}'
                                      .trim();
                              final uhid =
                                  (m['global_patient_id'] ??
                                          m['patient_reg_no'] ??
                                          '')
                                      .toString();
                              return DropdownMenuItem<int>(
                                value: mid,
                                child: Text(
                                  uhid.isNotEmpty ? '$name ($uhid)' : name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (v) {
                              setState(() => _selectedPatientMemberId = v);
                              _loadPendingTreatments();
                            },
                          )
                        else
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: scheme.primary.withValues(
                                alpha: 0.14,
                              ),
                              child: Icon(
                                Icons.person_outline,
                                color: scheme.primary,
                              ),
                            ),
                            title: Text(
                              '${_auth.selectedMember?['first_name'] ?? _auth.currentUser?.name ?? 'Patient'} ${_auth.selectedMember?['surname'] ?? ''}'
                                  .trim(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'UHID: ${_auth.selectedMember?['global_patient_id'] ?? _auth.currentUser?.globalPatientId ?? _auth.currentUser?.patientRegNo ?? '-'}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Doctor Selection
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Doctor & Reason',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue: int.tryParse(
                            '${_selectedDoctor?['id'] ?? ''}',
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Select Doctor *',
                            prefixIcon: Icon(Icons.medical_services_outlined),
                          ),
                          items: _doctors.map((d) {
                            final id = int.tryParse('${d['id'] ?? 0}') ?? 0;
                            final name =
                                (d['name'] ?? d['first_name'] ?? 'Doctor')
                                    .toString();
                            final dept = (d['department_name'] ?? '')
                                .toString();
                            final locked = d['bookable'] == false;
                            return DropdownMenuItem<int>(
                              value: id,
                              enabled: !locked,
                              child: Text(
                                '${dept.isNotEmpty ? 'Dr. $name ($dept)' : 'Dr. $name'}${locked ? ' — [Locked]' : ''}',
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
                          onChanged: (docId) {
                            final match = _doctors.firstWhereOrNull(
                              (d) => int.tryParse('${d['id'] ?? 0}') == docId,
                            );
                            setState(() {
                              _selectedDoctor = match;
                              _doctorSchedule = null;
                            });
                            if (docId != null) {
                              _loadDoctorSchedule(docId);
                            }
                          },
                        ),
                        if (_selectedTreatment == null &&
                            _selectedDoctor != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            consultationFee > 0
                                ? 'General consultation fee: ₹${_selectedDoctor!['consultation_fee']} · Treatment plan charges are billed separately.'
                                : 'This doctor’s consultation fee is not configured. The clinic must set it before booking.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: consultationFee > 0
                                      ? scheme.onSurfaceVariant
                                      : scheme.error,
                                ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (_pendingTreatments.isNotEmpty) ...[
                          DropdownButtonFormField<int?>(
                            initialValue: _selectedTreatment?.id,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Planned Treatment (Optional)',
                              prefixIcon: Icon(
                                Icons.medical_information_outlined,
                              ),
                            ),
                            items: [
                              const DropdownMenuItem<int?>(
                                child: Text('Routine Visit / New Consultation'),
                              ),
                              ..._pendingTreatments.map((t) {
                                final toothTag = t.tooth.isNotEmpty
                                    ? 'Tooth #${t.tooth} • '
                                    : '';
                                return DropdownMenuItem<int?>(
                                  value: t.id,
                                  child: Text(
                                    '$toothTag${t.problemName} (${_auth.currencySymbol}${t.totalPrice.round()})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }),
                            ],
                            onChanged: (mappingId) {
                              setState(() {
                                _selectedTreatment = mappingId == null
                                    ? null
                                    : _pendingTreatments.firstWhereOrNull(
                                        (e) => e.id == mappingId,
                                      );
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (_selectedTreatment == null)
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _visitReason,
                            decoration: const InputDecoration(
                              labelText: 'Visit Reason',
                              prefixIcon: Icon(Icons.healing_outlined),
                            ),
                            items: _reasons
                                .map(
                                  (r) => DropdownMenuItem<String>(
                                    value: r,
                                    child: Text(
                                      r,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _visitReason = v);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Date & Time
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Preferred Date & Time',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _selectedDate,
                                    firstDate: DateTime.now(),
                                    lastDate: DateTime.now().add(
                                      const Duration(days: 180),
                                    ),
                                  );
                                  if (picked != null) {
                                    setState(() => _selectedDate = picked);
                                  }
                                },
                                icon: const Icon(Icons.calendar_today_rounded),
                                label: Text(
                                  DateFormat('dd MMM yyyy')
                                      .format(_selectedDate),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: _selectedTime,
                                  );
                                  if (picked != null) {
                                    setState(() => _selectedTime = picked);
                                  }
                                },
                                icon: const Icon(Icons.schedule_rounded),
                                label: Text(
                                  _selectedTime.format(context),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _submitting ? null : _submitBooking,
                    icon: _submitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline_rounded),
                    label: Text(
                      _submitting ? 'Booking...' : 'Confirm Appointment',
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
