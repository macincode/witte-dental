import 'package:dio/dio.dart' show DioException, DioExceptionType, Options;
// import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../../core/utils/treatment_formatter.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/medical_reports_section.dart';
import '../shared/widgets/role_based_drawer.dart';
import 'patient_payments_content.dart';

dynamic _resolveActivePatientParam(AuthController auth) {
  final member = auth.selectedMember;
  final globalId =
      member?['global_patient_id']?.toString() ??
      auth.currentUser?.globalPatientId ??
      auth.currentUser?.patientRegNo;
  if (globalId != null &&
      RegExp('^(UHID|WDC|TMP)', caseSensitive: false).hasMatch(globalId)) {
    return globalId;
  }
  return member?['id'] ?? auth.currentUser?.id;
}

int? _resolveNumericMemberId(AuthController auth) {
  final raw = auth.selectedMember?['id'] ?? auth.currentUser?.id;
  if (raw is int) return raw;
  return int.tryParse(raw?.toString() ?? '');
}

class PatientAppointmentsScreen extends StatefulWidget {
  const PatientAppointmentsScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<PatientAppointmentsScreen> createState() =>
      _PatientAppointmentsScreenState();
}

class _PatientAppointmentsScreenState extends State<PatientAppointmentsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _appointments = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final patientParam = _resolveActivePatientParam(_auth);
      final numericId = _resolveNumericMemberId(_auth);

      var list = <dynamic>[];

      // 1. Canonical web endpoint (`DiagnosisSummary.jsx`) returning all
      // clinical fields, `summaries`, `has_next_appointment`, and statuses
      // (`Rescheduled`, `Open`, `Next`, `Completed`, `Cancel`).
      if (numericId != null) {
        final response = await _api.post(
          ApiEndpoints.patientAppointmentList,
          data: {'patient_id': numericId},
        );
        final body = response.data;
        if (body is Map && body['data'] is List) {
          list = body['data'] as List;
        }
      }

      // 2. UHID cross-branch fallback if patient has no branch member row or empty
      if (list.isEmpty && patientParam != null) {
        final paramStr = patientParam.toString();
        if (paramStr.startsWith('UHID')) {
          try {
            final crossRes = await _api.post(
              ApiEndpoints.crossBranchPatientData,
              data: {'patient_id': paramStr, 'data_type': 'appointments'},
            );
            final cBody = crossRes.data;
            if (cBody is Map && cBody['data'] is Map) {
              final nested = (cBody['data'] as Map)['appointments'];
              if (nested is List) list = nested;
            } else if (cBody is Map && cBody['data'] is List) {
              list = cBody['data'] as List;
            }
          } catch (_) {}
        }
      }

      // 3. Final fallback to legacy /patient_appointment
      if (list.isEmpty && patientParam != null) {
        final response = await _api.post(
          ApiEndpoints.patientAppointment,
          data: {'patient_id': patientParam},
        );
        final body = response.data;
        if (body is Map && body['data'] is List) {
          list = body['data'] as List;
        }
      }

      final normalized =
          list.whereType<Map>().map(Map<String, dynamic>.from).toList()
            ..sort((a, b) {
              final da = formatAppointmentDate(
                a['appointment_date'] ?? a['date'],
              );
              final db = formatAppointmentDate(
                b['appointment_date'] ?? b['date'],
              );
              final dateCmp = db.compareTo(da);
              if (dateCmp != 0) return dateCmp;
              final ia = int.tryParse('${a['id'] ?? ''}') ?? 0;
              final ib = int.tryParse('${b['id'] ?? ''}') ?? 0;
              return ib.compareTo(ia);
            });

      if (mounted) {
        setState(() {
          _appointments = normalized;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to load appointments: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: widget.embedded ? null : const RoleBasedDrawer(),
      floatingActionButton: widget.embedded
          ? null
          : FloatingActionButton.extended(
              backgroundColor: const Color(0xFF145BD9),
              foregroundColor: Colors.white,
              onPressed: () async {
                final booked = await Get.toNamed('/patient/appointments/book');
                if (booked == true) {
                  await _load();
                }
              },
              icon: const Icon(Icons.calendar_month_rounded),
              label: const Text(
                'Book Appointment',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: widget.embedded
            ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
            : AppLogoDrawerButton.auto(context),
        title: const Text('My Appointments'),
        actions: [
          if (_auth.hasModuleAccess('timeline'))
            Tooltip(
              message: 'Visit Timeline',
              child: IconButton(
                icon: const Icon(Icons.timeline_rounded),
                onPressed: () =>
                    Get.toNamed(AppConstants.patientVisitTimelineRoute),
              ),
            ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!))
          : RefreshIndicator(
              onRefresh: _load,
              child: _appointments.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(32),
                      children: [
                        const SizedBox(height: 80),
                        Icon(
                          Icons.event_available_rounded,
                          size: 56,
                          color: const Color(0xFF145BD9).withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No appointments found.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Book your next dental consultation in seconds.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: FilledButton.icon(
                            onPressed: () async {
                              final booked = await Get.toNamed(
                                '/patient/appointments/book',
                              );
                              if (booked == true) {
                                await _load();
                              }
                            },
                            icon: const Icon(Icons.calendar_month_rounded),
                            label: const Text('Book Appointment'),
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
                      itemCount: _appointments.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final item = _appointments[i];
                        final info = extractWebAppointmentInfo(item);
                        final statusInfo = formatWebAppointmentStatus(
                          item,
                          allAppointments: _appointments,
                        );
                        final scheme = Theme.of(context).colorScheme;
                        final dateTimeLabel = info.timeDisplay.isNotEmpty
                            ? '${info.dateDisplay} • ${info.timeDisplay}'
                            : info.dateDisplay;

                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _openAppointmentDetails(
                              context,
                              info,
                              statusInfo,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: scheme.primary.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          info.aptId,
                                          style: TextStyle(
                                            color: scheme.primary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            top: 3,
                                          ),
                                          child: Text(
                                            dateTimeLabel,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          HospitalStatusBadge(
                                            label: statusInfo.label,
                                          ),
                                          if (statusInfo.subtext != null) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              statusInfo.subtext!,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    info.diagnosisName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 14,
                                    runSpacing: 4,
                                    children: [
                                      _metaChip(
                                        context,
                                        Icons.person_outline_rounded,
                                        info.doctorName,
                                      ),
                                      _metaChip(
                                        context,
                                        Icons.medical_services_outlined,
                                        info.typeOrTooth,
                                      ),
                                      if (info.totalDisplay != '-')
                                        _metaChip(
                                          context,
                                          Icons.payments_outlined,
                                          info.totalDisplay,
                                        ),
                                    ],
                                  ),
                                  if (info.treatmentMethod != '-') ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      'Method: ${info.treatmentMethod}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                  if (info.branchName.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Branch: ${info.branchName}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                  if (info.summaries.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton.icon(
                                        onPressed: () =>
                                            _showSummarySheet(context, info),
                                        icon: const Icon(
                                          Icons.description_outlined,
                                          size: 16,
                                        ),
                                        label: Text(
                                          'View Summary (${info.summaries.length})',
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }

  Widget _metaChip(BuildContext context, IconData icon, String text) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: scheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  String _extractSummaryBody(Map<String, dynamic> s) {
    for (final key in const [
      'summary',
      'description',
      'notes',
      'clinical_notes',
      'treatment_summary',
      'content',
      'comment',
    ]) {
      final val = (s[key] ?? '').toString().trim();
      if (val.isNotEmpty && val != 'null') return val;
    }
    return '';
  }

  void _openAppointmentDetails(
    BuildContext context,
    WebAppointmentInfo info,
    WebAppointmentStatus statusInfo,
  ) {
    final combinedSummary = info.summaries
        .map((s) => stripHtmlSummary(_extractSummaryBody(s)))
        .where((text) => text.isNotEmpty)
        .join('\n\n');

    HospitalDetailSheet.show(
      context,
      title: info.diagnosisName,
      subtitle: '${info.aptId} • ${info.doctorName}',
      badge: statusInfo.label,
      icon: Icons.calendar_today_rounded,
      fields: [
        HospitalDetailField(
          label: 'Date & Time',
          value: info.timeDisplay.isNotEmpty
              ? '${info.dateDisplay} ${info.timeDisplay}'
              : info.dateDisplay,
          icon: Icons.schedule_rounded,
        ),
        HospitalDetailField(
          label: 'Type / Tooth No.',
          value: info.typeOrTooth,
          icon: Icons.medical_services_outlined,
        ),
        HospitalDetailField(
          label: 'Treatment Method',
          value: info.treatmentMethod,
          icon: Icons.healing_outlined,
        ),
        HospitalDetailField(
          label: 'Total',
          value: info.totalDisplay,
          icon: Icons.payments_outlined,
        ),
        if (statusInfo.subtext != null)
          HospitalDetailField(
            label: 'Schedule Note',
            value: statusInfo.subtext!,
            icon: Icons.event_repeat_rounded,
          ),
        if (info.branchName.isNotEmpty)
          HospitalDetailField(
            label: 'Branch',
            value: info.branchName,
            icon: Icons.local_hospital_outlined,
          ),
      ],
      notesTitle: combinedSummary.isNotEmpty ? 'Clinical Summary' : null,
      notes: combinedSummary.isNotEmpty ? combinedSummary : null,
    );
  }

  void _showSummarySheet(BuildContext context, WebAppointmentInfo info) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.58,
          minChildSize: 0.35,
          maxChildSize: 0.9,
          builder: (_, scrollController) => ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Text(
                'Clinical Summary • ${info.aptId}',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                '${info.diagnosisName} • ${info.dateDisplay}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const Divider(height: 24),
              ...info.summaries.map((s) {
                final body = _extractSummaryBody(s);
                final date = formatDisplayDate(
                  s['created_at'] ?? s['date'] ?? s['appointment_date'],
                );
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (date.isNotEmpty) ...[
                          Text(date, style: Theme.of(ctx).textTheme.labelSmall),
                          const SizedBox(height: 6),
                        ],
                        HospitalFormattedSummary(
                          rawSummary: body.isNotEmpty
                              ? body
                              : 'No details provided.',
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class PatientPrescriptionsScreen extends StatefulWidget {
  const PatientPrescriptionsScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<PatientPrescriptionsScreen> createState() =>
      _PatientPrescriptionsScreenState();
}

class _PatientPrescriptionsScreenState
    extends State<PatientPrescriptionsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final patientId =
          _resolveActivePatientParam(_auth) ?? _resolveNumericMemberId(_auth);
      final response = await _api.post(
        ApiEndpoints.patientPrescriptionListMapping,
        data: {'patient_id': patientId},
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      final body = response.data;
      final flattened = <Map<String, dynamic>>[];

      if (body is Map && body['data'] is List) {
        for (final entry in (body['data'] as List)) {
          if (entry is Map && entry['prescription'] is List) {
            final groupDate = (entry['date'] ?? '').toString();
            for (final p in (entry['prescription'] as List)) {
              if (p is Map) {
                flattened.add({
                  ...Map<String, dynamic>.from(p),
                  if (groupDate.isNotEmpty) 'group_date': groupDate,
                });
              }
            }
          } else if (entry is Map) {
            flattened.add(Map<String, dynamic>.from(entry));
          }
        }
      }

      if (mounted) setState(() => _items = flattened);
    } catch (e) {
      debugPrint('Failed to load patient prescriptions: $e');
      if (mounted) {
        setState(
          () => _error = 'Prescriptions couldn’t be loaded. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: widget.embedded ? null : const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: widget.embedded
            ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
            : AppLogoDrawerButton.auto(context),
        title: const Text('My Prescriptions'),
        actions: [
          const HospitalThemeAction(),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 42,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: _items.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('No prescriptions found.')),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final item = _items[i];
                        final med =
                            (item['sub_name'] ??
                                    item['medicine_name'] ??
                                    'Medicine')
                                .toString();
                        final qty = (item['quantity'] ?? '-').toString();
                        final amount = item['total_amt']?.toString();
                        final paymentRef = item['prescription_payment_id']
                            ?.toString();
                        final paymentStatus =
                            (item['status'] ??
                                    (paymentRef != null && paymentRef.isNotEmpty
                                        ? 'Recorded'
                                        : 'Unpaid'))
                                .toString();
                        final paymentMode = (item['payment_mode'] ?? '')
                            .toString();
                        final paymentChannel = (item['payment_channel'] ?? '')
                            .toString();
                        final paymentDetails = item['payment_details'] is Map
                            ? Map<String, dynamic>.from(
                                item['payment_details'] as Map,
                              )
                            : <String, dynamic>{};
                        final date =
                            (item['group_date'] ?? item['created_at'] ?? '')
                                .toString();
                        final schedule = [
                          if ('${item['morning'] ?? ''}' == '1' ||
                              item['morning'] == true)
                            'Morning',
                          if ('${item['afternoon'] ?? ''}' == '1' ||
                              item['afternoon'] == true)
                            'Afternoon',
                          if ('${item['evening'] ?? ''}' == '1' ||
                              item['evening'] == true)
                            'Evening',
                          if ('${item['night'] ?? ''}' == '1' ||
                              item['night'] == true)
                            'Night',
                        ].join(', ');

                        return Card(
                          child: ListTile(
                            onTap: () => HospitalDetailSheet.show(
                              context,
                              title: med,
                              subtitle: 'Quantity: $qty',
                              badge: 'Active',
                              icon: Icons.medication_outlined,
                              fields: [
                                HospitalDetailField(
                                  label: 'Dosage Schedule',
                                  value: schedule.isNotEmpty
                                      ? schedule
                                      : 'As directed by dentist',
                                  icon: Icons.schedule_rounded,
                                ),
                                HospitalDetailField(
                                  label: 'Prescribed Date',
                                  value: formatAppointmentDate(date),
                                  icon: Icons.calendar_today_outlined,
                                ),
                                if (amount != null)
                                  HospitalDetailField(
                                    label: 'Prescription Amount',
                                    value: '${_auth.currencySymbol}$amount',
                                    icon: Icons.payments_outlined,
                                  ),
                                HospitalDetailField(
                                  label: 'Payment Status',
                                  value: paymentStatus,
                                  icon: Icons.info_outline_rounded,
                                ),
                                if (paymentMode.isNotEmpty)
                                  HospitalDetailField(
                                    label: 'Payment Mode',
                                    value:
                                        '${paymentChannel == 'online' || paymentMode == 'online' ? 'Online' : 'Offline'}${paymentMode == 'online' ? '' : ' · ${paymentMode.replaceAll('_', ' ')}'}',
                                    icon: Icons.payments_outlined,
                                  ),
                                if (paymentDetails['method'] != null)
                                  HospitalDetailField(
                                    label: 'Online Method',
                                    value: '${paymentDetails['method']}'
                                        .toUpperCase(),
                                    icon: Icons.credit_card_outlined,
                                  ),
                                if (paymentRef != null && paymentRef.isNotEmpty)
                                  HospitalDetailField(
                                    label: 'Payment Reference',
                                    value: paymentRef,
                                    icon: Icons.tag_rounded,
                                  ),
                              ],
                            ),
                            leading: const CircleAvatar(
                              child: Icon(Icons.medication_outlined),
                            ),
                            title: Text(
                              '$med (Qty: $qty)',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${schedule.isNotEmpty ? 'Schedule: $schedule\n' : ''}'
                              '${date.isNotEmpty ? 'Date: $date\n' : ''}'
                              'Payment: $paymentStatus'
                              '${paymentMode.isNotEmpty ? ' • ${paymentChannel == 'online' || paymentMode == 'online' ? 'Online' : 'Offline'}${paymentMode == 'online' ? '' : ' · ${paymentMode.replaceAll('_', ' ')}'}' : ''}'
                              '${amount != null ? ' • ${_auth.currencySymbol}$amount' : ''}',
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}

class PatientHistoryScreen extends StatefulWidget {
  const PatientHistoryScreen({super.key});

  @override
  State<PatientHistoryScreen> createState() => _PatientHistoryScreenState();
}

class _PatientHistoryScreenState extends State<PatientHistoryScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _records = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final memberId = _resolveNumericMemberId(_auth);
      final userId = _auth.currentUser?.id;
      final uhid =
          (_auth.selectedMember?['global_patient_id'] ??
                  _auth.currentUser?.globalPatientId ??
                  _auth.currentUser?.patientRegNo ??
                  '')
              .toString()
              .trim();

      final response = await _api.get(
        ApiEndpoints.getMedicalRecords,
        queryParameters: {
          if (memberId != null && memberId > 0) 'patient_id': memberId,
          if (uhid.isNotEmpty) 'global_patient_id': uhid,
        },
        options: Options(
          validateStatus: (status) => status != null && status <= 422,
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          headers: const {'Connection': 'close'},
          extra: const {'suppressErrorPage': true},
        ),
      );
      final body = response.data;

      if (response.statusCode != null && response.statusCode! >= 400) {
        throw Exception(
          ApiServices.extractErrorMessage(
            body,
            fallback: 'Server returned status ${response.statusCode}.',
          ),
        );
      }

      var rawList = <Map<String, dynamic>>[];
      if (body is Map && body['data'] is List) {
        rawList = (body['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      } else if (body is Map && body['data'] is Map) {
        rawList = [Map<String, dynamic>.from(body['data'] as Map)];
      } else if (body is List) {
        rawList = body.whereType<Map>().map(Map<String, dynamic>.from).toList();
      }

      final parsed = rawList.where((r) {
        final pid = r['patient_id']?.toString();
        final rUhid = r['global_patient_id']?.toString().trim();
        return pid == null ||
            pid == memberId?.toString() ||
            pid == userId?.toString() ||
            (uhid.isNotEmpty && rUhid == uhid);
      }).toList();

      if (mounted) setState(() => _records = parsed);
    } catch (e) {
      if (mounted) {
        setState(() => _error = _formatHistoryError(e));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatHistoryError(Object error) {
    if (error is DioException) {
      final raw = '${error.message ?? ''} ${error.error ?? ''}'.toLowerCase();
      if (raw.contains('connection closed before full header was received') ||
          raw.contains('connection closed while receiving data') ||
          error.type == DioExceptionType.connectionError) {
        return 'Unable to reach the server right now (connection interrupted). Please tap Try Again.';
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'The request timed out while loading medical history. Please tap Try Again.';
      }
      return ApiServices.extractErrorMessage(
        error.response?.data,
        fallback: error.message ?? 'Could not load medical history.',
      );
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  @override
  Widget build(BuildContext context) {
    final memberId = _resolveNumericMemberId(_auth) ?? 0;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        drawer: const RoleBasedDrawer(),
        appBar: AppBar(
          leadingWidth: AppLogoDrawerButton.barLeadingWidth,
          titleSpacing: AppLogoDrawerButton.barTitleSpacing,
          leading: AppLogoDrawerButton.auto(context),
          title: const Text('Medical History & Reports'),
          actions: [
            const HospitalThemeAction(),
            if (_auth.hasModuleAccess('timeline'))
              Tooltip(
                message: 'Visit Timeline',
                child: IconButton(
                  icon: const Icon(Icons.timeline_rounded),
                  onPressed: () =>
                      Get.toNamed(AppConstants.patientVisitTimelineRoute),
                ),
              ),
            IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Medical History'),
              Tab(text: 'Medical Reports'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 48,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 14),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try Again'),
                      ),
                    ],
                  ),
                ),
              )
            else
              RefreshIndicator(
                onRefresh: _load,
                child: _records.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 120),
                          Center(child: Text('No medical history records.')),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _records.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final r = _records[i];
                          final flags = <String>[
                            if ('${r['astjma'] ?? ''}' == '1' ||
                                '${r['astjma'] ?? ''}'.toLowerCase() == 'yes')
                              'Asthma',
                            if ('${r['diabets'] ?? ''}' == '1' ||
                                '${r['diabets'] ?? ''}'.toLowerCase() == 'yes')
                              'Diabetes',
                            if ('${r['heart_problem'] ?? ''}' == '1' ||
                                '${r['heart_problem'] ?? ''}'.toLowerCase() ==
                                    'yes')
                              'Heart Condition',
                            if ('${r['epilepsy'] ?? ''}' == '1' ||
                                '${r['epilepsy'] ?? ''}'.toLowerCase() == 'yes')
                              'Epilepsy',
                            if ('${r['blood_disease'] ?? ''}' == '1' ||
                                '${r['blood_disease'] ?? ''}'.toLowerCase() ==
                                    'yes')
                              'Blood Disorder',
                          ];

                          return Card(
                            child: ListTile(
                              onTap: () => HospitalDetailSheet.show(
                                context,
                                title: (r['med_ran_id'] ?? 'Medical Record')
                                    .toString(),
                                subtitle: 'Health Screening Record',
                                fields: [
                                  HospitalDetailField(
                                    label: 'Reported Conditions',
                                    value: flags.isEmpty
                                        ? 'None reported'
                                        : flags.join(', '),
                                    icon: Icons.health_and_safety_outlined,
                                  ),
                                ],
                                notes: (r['other_conditions'] ?? '').toString(),
                              ),
                              leading: const CircleAvatar(
                                child: Icon(Icons.medical_information),
                              ),
                              title: Text(
                                (r['med_ran_id'] ?? 'Medical Record')
                                    .toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                'Conditions: ${flags.isEmpty ? 'None reported' : flags.join(', ')}'
                                '${(r['other_conditions'] ?? '').toString().isNotEmpty ? '\nNotes: ${r['other_conditions']}' : ''}',
                              ),
                            ),
                          );
                        },
                      ),
              ),
            MedicalReportsSection(patientId: memberId, canDelete: false),
          ],
        ),
      ),
    );
  }
}

class PatientPaymentsScreen extends StatefulWidget {
  const PatientPaymentsScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<PatientPaymentsScreen> createState() => _PatientPaymentsScreenState();
}

class _PatientPaymentsScreenState extends State<PatientPaymentsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<WebTreatmentPaymentItem> _treatmentPayments = [];
  List<Map<String, dynamic>> _payments = [];
  List<Map<String, dynamic>> _prescriptionPaymentGroups = [];

  List<Map<String, dynamic>> _extractMapList(dynamic body) {
    dynamic data = body;
    // API responses vary between a direct list, {data: [...]}, and
    // Laravel's nested {data: {data: [...]}} pagination envelope.
    for (var depth = 0; depth < 3 && data is Map; depth++) {
      final map = Map<String, dynamic>.from(data);
      if (map['data'] is List) {
        data = map['data'];
        break;
      }
      if (map['data'] is Map) {
        data = map['data'];
        continue;
      }
      break;
    }
    if (data is List) {
      return data.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    return const [];
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final patientId = _resolveNumericMemberId(_auth) ?? 0;
      final patientParam = _resolveActivePatientParam(_auth);
      final memberHosp = int.tryParse(
        '${_auth.selectedMember?['hospital_id'] ?? ''}',
      );
      final hospitalId = memberHosp ?? _auth.activeHospitalId ?? 1;

      final historyFuture = patientId > 0
          ? _api
                .get(
                  ApiEndpoints.patientPaymentHistory.replaceAll(
                    '{id}',
                    patientId.toString(),
                  ),
                  queryParameters: {'hospital_id': hospitalId},
                )
                .then<dynamic>((r) => r.data)
                .catchError((_) => null)
          : Future<dynamic>.value();

      final transFuture = _api
          .post(
            ApiEndpoints.listPaymentTrans,
            data: {
              'patient_id': patientParam ?? patientId,
              'hospital_id': hospitalId,
            },
          )
          .then<dynamic>((r) => r.data)
          .catchError((_) => null);

      final prescriptionFuture = _api
          .post(
            ApiEndpoints.patientPrescriptionListMapping,
            data: {'patient_id': patientParam ?? patientId},
            options: Options(extra: const {'suppressErrorPage': true}),
          )
          .then<dynamic>((r) => r.data)
          .catchError((_) => null);

      final results = await Future.wait<dynamic>([
        transFuture,
        historyFuture,
        prescriptionFuture,
      ]);
      final treatmentList = extractTreatmentPayments(results[0]);

      final historyBody = results[1];
      var rawList = <dynamic>[];
      if (historyBody is Map) {
        final data = historyBody['data'];
        if (data is List) {
          rawList = data;
        } else if (data is Map && data['data'] is List) {
          rawList = data['data'] as List;
        }
      }

      final rawPrescriptionGroups = _extractMapList(results[2]);

      if (mounted) {
        setState(() {
          _treatmentPayments = treatmentList;
          _prescriptionPaymentGroups = rawPrescriptionGroups;
          _payments = rawList
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to fetch payments: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final patientId = _resolveNumericMemberId(_auth) ?? 0;
    final user = _auth.currentUser;
    final selected = _auth.selectedMember;
    final memberName =
        '${selected?['first_name'] ?? ''} ${selected?['surname'] ?? ''}'.trim();
    final name = memberName.isNotEmpty ? memberName : (user?.name ?? 'Patient');
    final hospitalId =
        int.tryParse('${selected?['hospital_id'] ?? ''}') ??
        _auth.activeHospitalId ??
        1;

    return Scaffold(
      drawer: widget.embedded ? null : const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: widget.embedded
            ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
            : AppLogoDrawerButton.auto(context),
        title: const Text('My Payments'),
        actions: [
          const HospitalThemeAction(),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!))
          : RefreshIndicator(
              onRefresh: _load,
              child: PatientPaymentsContent(
                treatmentPayments: _treatmentPayments,
                onlineReceipts: _payments,
                prescriptionPaymentGroups: _prescriptionPaymentGroups,
                patientId: patientId,
                patientName: name,
                patientPhone: (selected?['phone'] ?? user?.phone)?.toString(),
                patientEmail: (selected?['email'] ?? user?.email)?.toString(),
                hospitalId: hospitalId,
                onPaymentSuccess: _load,
              ),
            ),
    );
  }
}

class PatientFamilyScreen extends StatelessWidget {
  const PatientFamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Family Members'),
      ),
      body: Obx(() {
        final members = auth.patientMembers;
        final selectedId = auth.selectedMember?['id'];

        if (members.isEmpty) {
          return const Center(
            child: Text('No linked family profiles for this mobile number.'),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: members.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, index) {
            final raw = members[index];
            if (raw is! Map) return const SizedBox.shrink();
            final m = Map<String, dynamic>.from(raw);
            final name = '${m['first_name'] ?? ''} ${m['surname'] ?? ''}'
                .trim();
            final uhid =
                (m['global_patient_id'] ??
                        m['patient_reg_no'] ??
                        'ID: ${m['id']}')
                    .toString();
            final isSelected = selectedId == m['id'];

            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Icon(
                    isSelected ? Icons.check_circle : Icons.person_outline,
                  ),
                ),
                title: Text(
                  name.isNotEmpty ? name : 'Family Member',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text('UHID: $uhid • ${m['phone'] ?? ''}'),
                trailing: isSelected
                    ? const Chip(label: Text('Active'))
                    : TextButton(
                        onPressed: () async {
                          await auth.selectPatientMember(m);
                          Get.snackbar(
                            'Profile Switched',
                            'Viewing records for $name',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        },
                        child: const Text('Switch'),
                      ),
              ),
            );
          },
        );
      }),
    );
  }
}

class PatientEnquiryScreen extends StatefulWidget {
  const PatientEnquiryScreen({super.key});

  @override
  State<PatientEnquiryScreen> createState() => _PatientEnquiryScreenState();
}

class _PatientEnquiryScreenState extends State<PatientEnquiryScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final TextEditingController _messageCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _messageCtrl.text.trim();
    if (text.isEmpty) {
      Get.snackbar(
        'Validation',
        'Please enter your enquiry message.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final patientId = _resolveNumericMemberId(_auth) ?? _auth.currentUser?.id;
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final response = await _api.post(
        ApiEndpoints.storeEnquiry,
        data: {'patient_id': patientId, 'date': today, 'enquiry': text},
      );
      final body = response.data;
      final ok =
          response.statusCode != null &&
          response.statusCode! < 300 &&
          !(body is Map && body['status'] == false);

      Get.snackbar(
        ok ? 'Sent' : 'Error',
        ok
            ? 'Your enquiry has been submitted to the clinic.'
            : ApiServices.extractErrorMessage(body),
        snackPosition: SnackPosition.BOTTOM,
      );
      if (ok) _messageCtrl.clear();
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to submit enquiry: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Send Clinic Enquiry'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Have a question for our dental care team? Send an enquiry directly to your branch.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _messageCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Enquiry Message',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              label: const Text('Submit Enquiry'),
            ),
          ],
        ),
      ),
    );
  }
}
