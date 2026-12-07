import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_appointment_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/appointment_screen.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';

class AppointmentlistManagement extends StatefulWidget {
  const AppointmentlistManagement({super.key});

  @override
  State<AppointmentlistManagement> createState() =>
      _AppointmentlistManagementState();
}

class _AppointmentlistManagementState extends State<AppointmentlistManagement> {
  final AdminAppointmentController _controller = Get.put(
    AdminAppointmentController(),
  );
  final AuthController _authController = Get.find<AuthController>();
  final TextEditingController _searchController = TextEditingController();
  final RxString _searchQuery = ''.obs;
  final RxString _statusFilter = 'All'.obs;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() {
    final docId = _authController.isDoctor
        ? _authController.currentUser?.id
        : null;
    return _controller.getAppointmentListData(doctorId: docId);
  }

  @override
  Widget build(BuildContext context) {
    const statuses = [
      'All',
      'Open',
      'Pending',
      'In Progress',
      'Completed',
      'Rescheduled',
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Appointments List'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () =>
                AppointmentDialogHelper.showBookingOptions(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 10, 15, 6),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => _searchQuery.value = v,
              decoration: InputDecoration(
                hintText: 'Search patient, doctor, or appointment ID...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: Obx(
              () => ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 15),
                itemCount: statuses.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final s = statuses[idx];
                  final selected = _statusFilter.value == s;
                  return ChoiceChip(
                    label: Text(s),
                    selected: selected,
                    onSelected: (_) => _statusFilter.value = s,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Obx(() {
              if (_controller.isLoading.value &&
                  _controller.adminAppointmentList.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              final query = _searchQuery.value.toLowerCase();
              final statusFilter = _statusFilter.value.toLowerCase();

              final items = _controller.adminAppointmentList.where((raw) {
                final a = raw as Map;
                final patientName =
                    '${a['patient_first_name'] ?? ''} ${a['patient_sur_name'] ?? a['patient_surname'] ?? ''}'
                        .trim()
                        .toLowerCase();
                final doctorName =
                    (a['doctor_name'] ?? a['doctor_first_name'] ?? '')
                        .toString()
                        .toLowerCase();
                final apptId = (a['appointment_id'] ?? a['id'] ?? '')
                    .toString()
                    .toLowerCase();
                final status = (a['appointment_status'] ?? '')
                    .toString()
                    .toLowerCase();

                final matchesQ =
                    query.isEmpty ||
                    patientName.contains(query) ||
                    doctorName.contains(query) ||
                    apptId.contains(query);
                final matchesStatus =
                    statusFilter == 'all' || status == statusFilter;
                return matchesQ && matchesStatus;
              }).toList();

              if (items.isEmpty) {
                return Center(
                  child: Text(
                    'No appointments found',
                    style: TextStyle(color: Colors.grey[500]),
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: _load,
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final a = Map<String, dynamic>.from(items[index] as Map);
                    final patientName =
                        '${a['patient_first_name'] ?? ''} ${a['patient_sur_name'] ?? a['patient_surname'] ?? ''}'
                            .trim();
                    final doctorName =
                        (a['doctor_name'] ?? a['doctor_first_name'] ?? 'Doctor')
                            .toString()
                            .trim();
                    final apptCode = (a['appointment_id'] ?? a['id'] ?? '')
                        .toString();
                    final status = (a['appointment_status'] ?? 'Open')
                        .toString();
                    final date = (a['appointment_date'] ?? '').toString();
                    final time = (a['appointment_time'] ?? '').toString();
                    final treatment =
                        (a['treatment_name'] ??
                                a['patient_treatment'] ??
                                'Consultation')
                            .toString();

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(14),
                        title: Text(
                          '$patientName • $apptCode',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text('Dr. $doctorName • $treatment'),
                            Text('$date  $time'),
                          ],
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (newStatus) {
                            final id = int.tryParse(a['id'].toString()) ?? 0;
                            if (id > 0) {
                              _controller.updateStatus(id, newStatus);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'Open', child: Text('Open')),
                            PopupMenuItem(
                              value: 'In Progress',
                              child: Text('In Progress'),
                            ),
                            PopupMenuItem(
                              value: 'Completed',
                              child: Text('Completed'),
                            ),
                            PopupMenuItem(
                              value: 'Cancelled',
                              child: Text('Cancelled'),
                            ),
                          ],
                          child: Chip(
                            label: Text(
                              status,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
