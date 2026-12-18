import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/treatment_workflow_service.dart';

/// Bottom sheet for booking an appointment from a mapped treatment item
/// (`store_appointment` with `treatment_id` and `service_id`) and doctor
/// schedule validation matching web `Book.jsx`.
class TreatmentBookingSheet extends StatefulWidget {
  const TreatmentBookingSheet({
    required this.patientId,
    required this.patientName,
    required this.treatmentId,
    required this.serviceId,
    required this.treatmentLabel,
    this.tooth,
    this.initialDoctorId,
    super.key,
  });

  final int patientId;
  final String patientName;
  final String treatmentId;
  final int serviceId;
  final String treatmentLabel;
  final String? tooth;
  final int? initialDoctorId;

  static Future<bool?> show(
    BuildContext context, {
    required int patientId,
    required String patientName,
    required String treatmentId,
    required int serviceId,
    required String treatmentLabel,
    String? tooth,
    int? initialDoctorId,
  }) {
    final theme = Theme.of(context);
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    return showModalBottomSheet<bool>(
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
      builder: (_) => TreatmentBookingSheet(
        patientId: patientId,
        patientName: patientName,
        treatmentId: treatmentId,
        serviceId: serviceId,
        treatmentLabel: treatmentLabel,
        tooth: tooth,
        initialDoctorId: initialDoctorId,
      ),
    );
  }

  @override
  State<TreatmentBookingSheet> createState() => _TreatmentBookingSheetState();
}

class _TreatmentBookingSheetState extends State<TreatmentBookingSheet> {
  final TreatmentWorkflowService _service = TreatmentWorkflowService();

  bool _loadingDoctors = true;
  bool _submitting = false;
  List<Map<String, dynamic>> _doctors = [];
  int? _selectedDoctorId;
  Map<String, dynamic>? _doctorSchedule;
  DateTime _selectedDate = DateTime.now();
  late TimeOfDay _selectedTime;
  String? _validationWarning;

  @override
  void initState() {
    super.initState();
    final nextHour = DateTime.now().add(const Duration(hours: 1));
    _selectedTime = TimeOfDay(hour: nextHour.hour.clamp(9, 19), minute: 0);
    _selectedDoctorId = widget.initialDoctorId;
    _loadDoctors();
  }

  Future<void> _loadDoctors() async {
    setState(() => _loadingDoctors = true);
    try {
      final list = await _service.fetchActiveDoctors();
      if (!mounted) return;
      setState(() {
        _doctors = list;
        if (_selectedDoctorId != null &&
            list.any((d) => '${d['id']}' == '$_selectedDoctorId')) {
          _loadSchedule(_selectedDoctorId!);
        } else if (list.isNotEmpty) {
          _selectedDoctorId = int.tryParse('${list.first['id']}');
          if (_selectedDoctorId != null) _loadSchedule(_selectedDoctorId!);
        }
      });
    } catch (e) {
      if (mounted) {
        Get.snackbar(
          'Doctors Unavailable',
          '$e',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loadingDoctors = false);
    }
  }

  Future<void> _loadSchedule(int doctorId) async {
    final sched = await _service.fetchDoctorSchedule(doctorId);
    if (!mounted) return;
    setState(() {
      _doctorSchedule = sched;
      _recheckValidation();
    });
  }

  void _recheckValidation() {
    _validationWarning = TreatmentWorkflowService.validateDoctorSlot(
      schedule: _doctorSchedule,
      date: _selectedDate,
      hour: _selectedTime.hour,
      minute: _selectedTime.minute,
    );
  }

  Future<void> _submit() async {
    if (_selectedDoctorId == null) {
      Get.snackbar('Doctor Required', 'Please select a doctor.');
      return;
    }
    _recheckValidation();
    if (_validationWarning != null) {
      setState(() {});
      return;
    }

    setState(() => _submitting = true);
    try {
      await _service.bookTreatmentAppointment(
        patientId: widget.patientId,
        doctorId: _selectedDoctorId!,
        treatmentId: widget.treatmentId,
        serviceId: widget.serviceId,
        date: _selectedDate,
        hour: _selectedTime.hour,
        minute: _selectedTime.minute,
        toothId: widget.tooth,
        treatmentName: widget.treatmentLabel,
      );
      unawaited(HapticFeedback.mediumImpact());
      if (!mounted) return;
      Navigator.of(context).pop(true);
      Get.snackbar(
        'Appointment Booked',
        'Scheduled ${widget.treatmentLabel} for ${widget.patientName}.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppTheme.successColor,
        colorText: Colors.white,
      );
    } catch (e) {
      if (mounted) {
        Get.snackbar(
          'Booking Failed',
          '$e',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red.withValues(alpha: 0.9),
          colorText: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 18 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.event_available_rounded,
                    color: scheme.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Book Treatment Appointment',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.patientName} • ${widget.treatmentLabel}'
                        '${(widget.tooth ?? '').isNotEmpty ? ' (Tooth #${widget.tooth})' : ''}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (_loadingDoctors)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              DropdownButtonFormField<int>(
                initialValue: _selectedDoctorId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Select Doctor *',
                  prefixIcon: Icon(Icons.medical_services_outlined),
                ),
                items: _doctors.map((d) {
                  final id = int.tryParse('${d['id'] ?? 0}') ?? 0;
                  final name = (d['name'] ?? d['first_name'] ?? 'Doctor')
                      .toString();
                  final dept = (d['department_name'] ?? '').toString();
                  return DropdownMenuItem<int>(
                    value: id,
                    child: Text(
                      dept.isNotEmpty ? 'Dr. $name ($dept)' : 'Dr. $name',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (docId) {
                  setState(() {
                    _selectedDoctorId = docId;
                    _doctorSchedule = null;
                    _validationWarning = null;
                  });
                  if (docId != null) _loadSchedule(docId);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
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
                          setState(() {
                            _selectedDate = picked;
                            _recheckValidation();
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today_rounded, size: 18),
                      label: Text(
                        DateFormat('dd MMM yyyy').format(_selectedDate),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _selectedTime,
                        );
                        if (picked != null) {
                          setState(() {
                            _selectedTime = picked;
                            _recheckValidation();
                          });
                        }
                      },
                      icon: const Icon(Icons.schedule_rounded, size: 18),
                      label: Text(_selectedTime.format(context)),
                    ),
                  ),
                ],
              ),
              if (_validationWarning != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: pureDark
                        ? const Color(0xFF2A1805)
                        : AppTheme.warningColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.warningColor.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: isDark
                            ? const Color(0xFFFBBF24)
                            : const Color(0xFFB45309),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _validationWarning!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFFBBF24)
                                : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _submitting ? null : _submit,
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
                  label: Text(_submitting ? 'Booking...' : 'Confirm Booking'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
