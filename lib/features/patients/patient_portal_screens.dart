import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/services/dio_service.dart';
import '../../core/utils/treatment_formatter.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../payments/razorpay_payment_helper.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/medical_reports_section.dart';
import '../shared/widgets/role_based_drawer.dart';

dynamic _resolveActivePatientParam(AuthController auth) {
  final member = auth.selectedMember;
  final globalId =
      member?['global_patient_id']?.toString() ??
      auth.currentUser?.globalPatientId ??
      auth.currentUser?.patientRegNo;
  if (globalId != null && globalId.startsWith('UHID')) {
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
  const PatientAppointmentsScreen({super.key});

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

      var response = await _api.post(
        ApiEndpoints.patientAppointment,
        data: {'patient_id': patientParam},
      );
      var body = response.data;
      List<dynamic> list = (body is Map && body['data'] is List)
          ? body['data'] as List
          : [];

      if (list.isEmpty && numericId != null) {
        response = await _api.post(
          ApiEndpoints.patientAppointmentList,
          data: {'patient_id': numericId},
        );
        body = response.data;
        if (body is Map && body['data'] is List) {
          list = body['data'] as List;
        }
      }

      if (mounted) {
        setState(() {
          _appointments = list
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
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
      drawer: const RoleBasedDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final booked = await Get.toNamed('/patient/appointments/book');
          if (booked == true) {
            await _load();
          }
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Book Visit'),
      ),
      appBar: AppBar(
        title: const Text('My Appointments'),
        actions: [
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
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('No appointments found.')),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _appointments.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final item = _appointments[i];
                        final treatment = formatTreatmentSummary(item);
                        final doctor = formatDoctorName(
                          item['doctor_name'] ?? item['doctor_first_name'],
                        );
                        final status =
                            (item['appointment_status'] ?? 'Scheduled')
                                .toString();
                        final branch = (item['hospital_name'] ?? '').toString();
                        final date = formatAppointmentDate(
                          item['appointment_date'],
                        );

                        return Card(
                          child: ListTile(
                            onTap: () => HospitalDetailSheet.show(
                              context,
                              title: treatment,
                              subtitle: doctor,
                              badge: status,
                              icon: Icons.calendar_today_rounded,
                              fields: [
                                HospitalDetailField(
                                  label: 'Date & Time',
                                  value:
                                      '$date ${item['appointment_time'] ?? ''}',
                                  icon: Icons.schedule_rounded,
                                ),
                                if (branch.isNotEmpty)
                                  HospitalDetailField(
                                    label: 'Branch',
                                    value: branch,
                                    icon: Icons.local_hospital_outlined,
                                  ),
                              ],
                            ),
                            leading: const CircleAvatar(
                              child: Icon(Icons.calendar_today),
                            ),
                            title: Text(
                              treatment,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '$doctor • $date ${item['appointment_time'] ?? ''}'
                              '${branch.isNotEmpty ? '\nBranch: $branch' : ''}',
                            ),
                            isThreeLine: branch.isNotEmpty,
                            trailing: Chip(
                              label: Text(status),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}

class PatientPrescriptionsScreen extends StatefulWidget {
  const PatientPrescriptionsScreen({super.key});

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
          _resolveNumericMemberId(_auth) ?? _resolveActivePatientParam(_auth);
      final response = await _api.post(
        ApiEndpoints.patientPrescriptionListMapping,
        data: {'patient_id': patientId},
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
      if (mounted) setState(() => _error = 'Failed to load prescriptions: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        title: const Text('My Prescriptions'),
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
                              '${date.isNotEmpty ? 'Date: $date' : ''}',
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
      final response = await _api.get(ApiEndpoints.getMedicalRecords);
      final body = response.data;
      final memberId = _resolveNumericMemberId(_auth);
      final userId = _auth.currentUser?.id;

      List<Map<String, dynamic>> parsed = [];
      if (body is Map && body['data'] is List) {
        parsed = (body['data'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((r) {
              final pid = r['patient_id']?.toString();
              return pid == null ||
                  pid == memberId?.toString() ||
                  pid == userId?.toString();
            })
            .toList();
      }
      if (mounted) setState(() => _records = parsed);
    } catch (e) {
      if (mounted)
        setState(() => _error = 'Failed to load medical history: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final memberId = _resolveNumericMemberId(_auth) ?? 0;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        drawer: const RoleBasedDrawer(),
        appBar: AppBar(
          title: const Text('Medical History & Reports'),
          actions: [
            const HospitalThemeAction(),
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
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(child: Text(_error!))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _records.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Center(
                                child: Text('No medical history records.'),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: _records.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final r = _records[i];
                              final flags = <String>[
                                if ('${r['astjma'] ?? ''}' == '1' ||
                                    '${r['astjma'] ?? ''}'.toLowerCase() ==
                                        'yes')
                                  'Asthma',
                                if ('${r['diabets'] ?? ''}' == '1' ||
                                    '${r['diabets'] ?? ''}'.toLowerCase() ==
                                        'yes')
                                  'Diabetes',
                                if ('${r['heart_problem'] ?? ''}' == '1' ||
                                    '${r['heart_problem'] ?? ''}'
                                            .toLowerCase() ==
                                        'yes')
                                  'Heart Condition',
                                if ('${r['epilepsy'] ?? ''}' == '1' ||
                                    '${r['epilepsy'] ?? ''}'.toLowerCase() ==
                                        'yes')
                                  'Epilepsy',
                                if ('${r['blood_disease'] ?? ''}' == '1' ||
                                    '${r['blood_disease'] ?? ''}'
                                            .toLowerCase() ==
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
                                    icon: Icons.medical_information_rounded,
                                    fields: [
                                      HospitalDetailField(
                                        label: 'Reported Conditions',
                                        value: flags.isEmpty
                                            ? 'None reported'
                                            : flags.join(', '),
                                        icon: Icons.health_and_safety_outlined,
                                      ),
                                    ],
                                    notes: (r['other_conditions'] ?? '')
                                        .toString(),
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
            MedicalReportsSection(
              patientId: memberId,
              canUpload: true,
              canDelete: false,
            ),
          ],
        ),
      ),
    );
  }
}

class PatientPaymentsScreen extends StatefulWidget {
  const PatientPaymentsScreen({super.key});

  @override
  State<PatientPaymentsScreen> createState() => _PatientPaymentsScreenState();
}

class _PatientPaymentsScreenState extends State<PatientPaymentsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _payments = [];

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
      final hospitalId = _auth.activeHospitalId ?? 1;
      final url = ApiEndpoints.patientPaymentHistory.replaceAll(
        '{id}',
        patientId.toString(),
      );

      final response = await _api.get(
        url,
        queryParameters: {'hospital_id': hospitalId},
      );
      final body = response.data;
      List<dynamic> rawList = [];
      if (body is Map) {
        final data = body['data'];
        if (data is List) {
          rawList = data;
        } else if (data is Map && data['data'] is List) {
          rawList = data['data'] as List;
        }
      }
      if (mounted) {
        setState(() {
          _payments = rawList
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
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
    return Scaffold(
      drawer: const RoleBasedDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          final memberId = _resolveNumericMemberId(_auth) ?? 0;
          if (memberId <= 0) return;
          final user = _auth.currentUser;
          final name = (user?.name ?? 'Patient').toString();
          RazorpayPaymentSheet.show(
            context,
            patientId: memberId,
            patientName: name,
            patientPhone: user?.phone,
            patientEmail: user?.email,
            hospitalId: _auth.activeHospitalId ?? 1,
            onSuccess: _load,
          );
        },
        icon: const Icon(Icons.credit_card_rounded),
        label: const Text('Pay Online'),
      ),
      appBar: AppBar(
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
              child: _payments.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('No payment records found.')),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _payments.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final p = _payments[i];
                        final amount = (p['amount'] ?? 0).toString();
                        final desc = (p['description'] ?? 'Dental Payment')
                            .toString();
                        final status = (p['status'] ?? 'pending').toString();

                        return Card(
                          child: ListTile(
                            onTap: () => HospitalDetailSheet.show(
                              context,
                              title: desc,
                              subtitle: 'Payment Receipt',
                              badge: status.toUpperCase(),
                              icon: Icons.receipt_long_rounded,
                              fields: [
                                HospitalDetailField(
                                  label: 'Amount',
                                  value: '₹$amount',
                                  icon: Icons.payments_outlined,
                                ),
                                HospitalDetailField(
                                  label: 'Payment Method',
                                  value: (p['payment_method'] ?? 'online')
                                      .toString(),
                                  icon: Icons.credit_card_outlined,
                                ),
                                HospitalDetailField(
                                  label: 'Date',
                                  value: (p['created_at'] ?? '').toString(),
                                  icon: Icons.schedule_rounded,
                                ),
                              ],
                            ),
                            leading: const CircleAvatar(
                              child: Icon(Icons.receipt_long),
                            ),
                            title: Text(
                              desc,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${p['payment_method'] ?? 'online'} • ${p['created_at'] ?? ''}',
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '₹$amount',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  status.toUpperCase(),
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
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
      appBar: AppBar(title: const Text('Family Members')),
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
      appBar: AppBar(title: const Text('Send Clinic Enquiry')),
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
