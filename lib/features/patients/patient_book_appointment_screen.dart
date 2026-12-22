// ignore_for_file: use_late_for_private_fields_and_variables, unused_field

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/app_avatar.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../shared/widgets/theme_aware_app_bar.dart';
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
  Map<String, dynamic>? _depositPolicy;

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
    _loadDepositPolicy();
  }

  Future<void> _loadDepositPolicy() async {
    try {
      final res = await _api.get(ApiEndpoints.bookingDepositsPolicy);
      if (res.data is Map &&
          res.data['status'] == true &&
          res.data['data'] is Map) {
        if (mounted) {
          setState(
            () => _depositPolicy = Map<String, dynamic>.from(
              res.data['data'] as Map,
            ),
          );
        }
      }
    } catch (_) {}
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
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

  String? _workingHoursSummaryForSelectedDay() {
    final sched = _doctorSchedule;
    if (sched == null) return null;
    final dayName = DateFormat('EEEE').format(_selectedDate);
    final weekly = sched['schedule'];
    if (weekly is Map && weekly[dayName] is Map) {
      final daySched = Map<String, dynamic>.from(weekly[dayName] as Map);
      if (daySched['isWorking'] == false) return null;
      final start = (daySched['startTime'] ?? '').toString();
      final end = (daySched['endTime'] ?? '').toString();
      if (start.isNotEmpty && end.isNotEmpty) {
        return 'Available $dayName • $start – $end';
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final mutedSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.5 : 0.45);

    final members = _auth.patientMembers;
    final consultationFee =
        int.tryParse('${_selectedDoctor?['consultation_fee'] ?? 0}') ?? 0;
    final activeBranch = (_auth.currentHospital?['name'] ?? '')
        .toString()
        .trim();
    final scheduleError = _selectedDoctor != null ? _validateSchedule() : null;
    final workingSummary = _selectedDoctor != null
        ? _workingHoursSummaryForSelectedDay()
        : null;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: ThemeAwareAppBar(
        title: 'Book Appointment',
        subtitle: activeBranch.isNotEmpty
            ? activeBranch
            : 'Schedule your clinic visit',
        showDrawerLogo: true,
        // Preserved Refresh action for reuse:
        // actions: [
        //   AppBarActionButton(
        //     tooltip: 'Refresh doctors',
        //     icon: Icons.refresh_rounded,
        //     onPressed: () {
        //       HapticUtils.light();
        //       _loadDoctors();
        //     },
        //   ),
        // ],
      ),
      body: _loadingDoctors
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              children: [
                // Step 1: Booking Profile
                _BookingSectionCard(
                  stepNumber: '1',
                  title: 'Booking For',
                  subtitle: 'Select the patient profile for this visit',
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                  child: members.length > 1
                      ? DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue: _selectedPatientMemberId,
                          decoration: const InputDecoration(
                            labelText: 'Select Family Member',
                            prefixIcon: Icon(Icons.family_restroom_rounded),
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
                            HapticUtils.selection();
                            setState(() => _selectedPatientMemberId = v);
                            _loadPendingTreatments();
                          },
                        )
                      : Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: mutedSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(
                                    alpha: pureDark ? 0.22 : 0.12,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.person_outline_rounded,
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${_auth.selectedMember?['first_name'] ?? _auth.currentUser?.name ?? 'Patient'} ${_auth.selectedMember?['surname'] ?? ''}'
                                          .trim(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'UHID: ${_auth.selectedMember?['global_patient_id'] ?? _auth.currentUser?.globalPatientId ?? _auth.currentUser?.patientRegNo ?? '-'}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
                const SizedBox(height: 14),

                // Step 2: Doctor & Reason
                _BookingSectionCard(
                  stepNumber: '2',
                  title: 'Dentist & Visit Reason',
                  subtitle: 'Choose your doctor and purpose of visit',
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: int.tryParse(
                          '${_selectedDoctor?['id'] ?? ''}',
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Select Doctor *',
                          prefixIcon: Icon(Icons.medical_services_outlined),
                        ),
                        selectedItemBuilder: (context) => _doctors.map((d) {
                          final name =
                              (d['name'] ?? d['first_name'] ?? 'Doctor')
                                  .toString();
                          final dept = (d['department_name'] ?? '').toString();
                          final locked = d['bookable'] == false;
                          return Row(
                            children: [
                              AppAvatar(
                                imageUrl: d['image']?.toString(),
                                name: name,
                                size: 22,
                                backgroundColor: scheme.primary.withValues(
                                  alpha: 0.12,
                                ),
                                foregroundColor: scheme.primary,
                                fontSize: 10,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${dept.isNotEmpty ? 'Dr. $name ($dept)' : 'Dr. $name'}${locked ? ' — [Locked]' : ''}',
                                  overflow: TextOverflow.ellipsis,
                                  style: locked
                                      ? TextStyle(color: scheme.error)
                                      : null,
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                        items: _doctors.map((d) {
                          final id = int.tryParse('${d['id'] ?? 0}') ?? 0;
                          final name =
                              (d['name'] ?? d['first_name'] ?? 'Doctor')
                                  .toString();
                          final dept = (d['department_name'] ?? '').toString();
                          final locked = d['bookable'] == false;
                          return DropdownMenuItem<int>(
                            value: id,
                            enabled: !locked,
                            child: Row(
                              children: [
                                AppAvatar(
                                  imageUrl: d['image']?.toString(),
                                  name: name,
                                  size: 28,
                                  backgroundColor: scheme.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                  foregroundColor: scheme.primary,
                                  fontSize: 11,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${dept.isNotEmpty ? 'Dr. $name ($dept)' : 'Dr. $name'}${locked ? ' — [Locked]' : ''}',
                                    overflow: TextOverflow.ellipsis,
                                    style: locked
                                        ? TextStyle(color: scheme.error)
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (docId) {
                          HapticUtils.selection();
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
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (consultationFee > 0
                                        ? scheme.primary
                                        : scheme.error)
                                    .withValues(alpha: pureDark ? 0.16 : 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color:
                                  (consultationFee > 0
                                          ? scheme.primary
                                          : scheme.error)
                                      .withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                consultationFee > 0
                                    ? Icons.payments_outlined
                                    : Icons.info_outline_rounded,
                                size: 17,
                                color: consultationFee > 0
                                    ? scheme.primary
                                    : scheme.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  consultationFee > 0
                                      ? 'Consultation fee: ${_auth.currencySymbol}${_selectedDoctor!['consultation_fee']} · Treatment charges are billed separately.'
                                      : 'This doctor’s consultation fee is not configured. The clinic must set it before booking.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: consultationFee > 0
                                        ? scheme.onSurface
                                        : scheme.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_pendingTreatments.isNotEmpty) ...[
                        const SizedBox(height: 12),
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
                            HapticUtils.selection();
                            setState(() {
                              _selectedTreatment = mappingId == null
                                  ? null
                                  : _pendingTreatments.firstWhereOrNull(
                                      (e) => e.id == mappingId,
                                    );
                            });
                          },
                        ),
                      ],
                      if (_selectedTreatment == null) ...[
                        const SizedBox(height: 14),
                        Text(
                          'Visit Reason',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _reasons.map((r) {
                            final selected = _visitReason == r;
                            return ChoiceChip(
                              label: Text(r),
                              selected: selected,
                              showCheckmark: false,
                              onSelected: (_) {
                                HapticUtils.selection();
                                setState(() => _visitReason = r);
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Step 3: Date & Time
                _BookingSectionCard(
                  stepNumber: '3',
                  title: 'Preferred Date & Time',
                  subtitle: 'Tap to pick your convenient slot',
                  cardColor: cardColor,
                  borderColor: borderColor,
                  pureDark: pureDark,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _PickerTile(
                              icon: Icons.calendar_today_rounded,
                              label: DateFormat('EEEE').format(_selectedDate),
                              value: DateFormat('dd MMM yyyy')
                                  .format(_selectedDate),
                              color: scheme.primary,
                              mutedSurface: mutedSurface,
                              borderColor: borderColor,
                              pureDark: pureDark,
                              onTap: () async {
                                HapticUtils.selection();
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
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _PickerTile(
                              icon: Icons.schedule_rounded,
                              label: 'Time Slot',
                              value: _selectedTime.format(context),
                              color: AppTheme.tealAccent,
                              mutedSurface: mutedSurface,
                              borderColor: borderColor,
                              pureDark: pureDark,
                              onTap: () async {
                                HapticUtils.selection();
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: _selectedTime,
                                );
                                if (picked != null) {
                                  setState(() => _selectedTime = picked);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      if (scheduleError != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.warningColor.withValues(
                              alpha: pureDark ? 0.18 : 0.10,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppTheme.warningColor.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                size: 18,
                                color: AppTheme.warningColor,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  scheduleError,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else if (workingSummary != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.successColor.withValues(
                              alpha: pureDark ? 0.18 : 0.10,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppTheme.successColor.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 17,
                                color: AppTheme.successColor,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  workingSummary,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                if (_selectedDoctor != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: pureDark ? 0.14 : 0.06,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: scheme.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_available_rounded,
                          color: scheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dr. ${_selectedDoctor!['name'] ?? _selectedDoctor!['first_name'] ?? 'Doctor'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                '${DateFormat('EEE, dd MMM').format(_selectedDate)} at ${_selectedTime.format(context)} • ${_selectedTreatment?.problemName ?? _visitReason}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _submitting ? null : _submitBooking,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _submitting
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline_rounded),
                    label: Text(
                      _submitting ? 'Booking...' : 'Confirm Appointment',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _BookingSectionCard extends StatelessWidget {
  const _BookingSectionCard({
    required this.stepNumber,
    required this.title,
    required this.subtitle,
    required this.cardColor,
    required this.borderColor,
    required this.pureDark,
    required this.child,
  });

  final String stepNumber;
  final String title;
  final String subtitle;
  final Color cardColor;
  final Color borderColor;
  final bool pureDark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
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
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(
                    alpha: pureDark ? 0.24 : 0.12,
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Center(
                  child: Text(
                    stepNumber,
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.mutedSurface,
    required this.borderColor,
    required this.pureDark,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color mutedSurface;
  final Color borderColor;
  final bool pureDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: mutedSurface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: pureDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
