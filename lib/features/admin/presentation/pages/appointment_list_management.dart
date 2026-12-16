import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/core/utils/treatment_formatter.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_appointment_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/appointment_screen.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';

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
    final args = Get.arguments;
    if (args is Map) {
      final sf = args['statusFilter']?.toString().trim();
      if (sf != null && sf.isNotEmpty) {
        _statusFilter.value = sf;
      }
      final sq = args['searchQuery']?.toString().trim();
      if (sq != null && sq.isNotEmpty) {
        _searchController.text = sq;
        _searchQuery.value = sq;
      }
    }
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
      'Today',
      'Open',
      'Next',
      'Pending',
      'In Progress',
      'Completed',
      'Rescheduled',
      'Cancelled',
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Appointments List'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () =>
                AppointmentDialogHelper.showBookingOptions(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: HospitalSearchField(
              controller: _searchController,
              hintText: 'Search patient, doctor, treatment, or ID...',
              onChanged: (v) => _searchQuery.value = v,
            ),
          ),
          SizedBox(
            height: 44,
            child: Obx(() {
              final activeFilter = _statusFilter.value;
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: statuses.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final s = statuses[idx];
                  return ChoiceChip(
                    label: Text(s),
                    selected: activeFilter == s,
                    onSelected: (_) => _statusFilter.value = s,
                  );
                },
              );
            }),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Obx(() {
              if (_controller.isLoading.value &&
                  _controller.adminAppointmentList.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              final query = _searchQuery.value.toLowerCase();
              final statusFilter = _statusFilter.value.toLowerCase().replaceAll(
                ' ',
                '',
              );
              final now = DateTime.now();
              final todayStr =
                  '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

              final items = _controller.adminAppointmentList.where((raw) {
                final a = Map<String, dynamic>.from(raw as Map);
                final patientName =
                    '${a['patient_first_name'] ?? ''} ${a['patient_sur_name'] ?? a['patient_surname'] ?? ''}'
                        .trim()
                        .toLowerCase();
                final doctorName = formatDoctorName(
                  a['doctor_name'] ?? a['doctor_first_name'],
                ).toLowerCase();
                final treatment = formatTreatmentSummary(a).toLowerCase();
                final apptId = (a['appointment_id'] ?? a['id'] ?? '')
                    .toString()
                    .toLowerCase();
                final status = (a['appointment_status'] ?? '')
                    .toString()
                    .toLowerCase()
                    .replaceAll(' ', '');
                final normalizedStatus = status == 'cancelled'
                    ? 'cancel'
                    : status;
                final apptDate = formatAppointmentDate(a['appointment_date']);

                final matchesQ =
                    query.isEmpty ||
                    patientName.contains(query) ||
                    doctorName.contains(query) ||
                    treatment.contains(query) ||
                    apptId.contains(query);
                final normalizedFilter = statusFilter == 'cancelled'
                    ? 'cancel'
                    : statusFilter;
                final matchesStatus =
                    statusFilter == 'all' ||
                    (statusFilter == 'today'
                        ? apptDate.startsWith(todayStr)
                        : normalizedStatus == normalizedFilter);
                return matchesQ && matchesStatus;
              }).toList();

              if (items.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () async {
                    HapticUtils.medium();
                    await _load();
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      HospitalEmptyState(
                        icon: Icons.event_busy_outlined,
                        title: 'No appointments found',
                        subtitle: 'Try adjusting your search or status filter.',
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () async {
                  HapticUtils.medium();
                  await _load();
                },
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final a = Map<String, dynamic>.from(items[index] as Map);
                    final patientName =
                        '${a['patient_first_name'] ?? ''} ${a['patient_sur_name'] ?? a['patient_surname'] ?? ''}'
                            .trim();
                    final doctorName = formatDoctorName(
                      a['doctor_name'] ?? a['doctor_first_name'],
                    );
                    final apptCode = (a['appointment_id'] ?? a['id'] ?? '')
                        .toString();
                    final status = (a['appointment_status'] ?? 'Open')
                        .toString();
                    final date = formatAppointmentDate(a['appointment_date']);
                    final time = (a['appointment_time'] ?? '')
                        .toString()
                        .trim();
                    final treatment = formatTreatmentSummary(a);

                    final card = Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          HapticUtils.light();
                          AppointmentDialogHelper.showDetailSheet(
                            context,
                            a,
                            _controller,
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      patientName.isNotEmpty
                                          ? '$patientName • $apptCode'
                                          : apptCode,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  HospitalStatusBadge(label: status),
                                  PopupMenuButton<String>(
                                    tooltip: 'Update Status',
                                    icon: const Icon(Icons.more_vert, size: 20),
                                    onSelected: (newStatus) async {
                                      HapticUtils.selection();
                                      final id =
                                          int.tryParse(a['id'].toString()) ?? 0;
                                      if (id <= 0) return;
                                      if (newStatus == 'Reschedule') {
                                        AppointmentDialogHelper.showRescheduleSheet(
                                          context,
                                          a,
                                          _controller,
                                        );
                                        return;
                                      }
                                      if (newStatus == 'Cancel') {
                                        final confirmed =
                                            await showDialog<bool>(
                                              context: context,
                                              builder: (dialogContext) =>
                                                  AlertDialog(
                                                    title: const Text(
                                                      'Cancel appointment?',
                                                    ),
                                                    content: const Text(
                                                      'This will mark the general appointment as cancelled. '
                                                      'Appointments with a payment recorded or payment in progress '
                                                      'must be resolved first.',
                                                    ),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.of(
                                                              dialogContext,
                                                            ).pop(false),
                                                        child: const Text(
                                                          'Keep appointment',
                                                        ),
                                                      ),
                                                      FilledButton.tonal(
                                                        onPressed: () =>
                                                            Navigator.of(
                                                              dialogContext,
                                                            ).pop(true),
                                                        child: const Text(
                                                          'Cancel appointment',
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                            );
                                        if (confirmed != true) return;
                                      }
                                      await _controller.updateStatus(
                                        id,
                                        newStatus,
                                      );
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(
                                        value: 'Open',
                                        child: Text('Open'),
                                      ),
                                      const PopupMenuItem(
                                        value: 'Inprogress',
                                        child: Text('In Progress'),
                                      ),
                                      const PopupMenuItem(
                                        value: 'Completed',
                                        child: Text('Completed'),
                                      ),
                                      if (status.toLowerCase() == 'open')
                                        const PopupMenuItem(
                                          value: 'Reschedule',
                                          child: Text('Reschedule'),
                                        ),
                                      if ((a['service_id'] ?? 0).toString() ==
                                              '0' &&
                                          [
                                            'open',
                                            'next',
                                          ].contains(status.toLowerCase()))
                                        const PopupMenuItem(
                                          value: 'Cancel',
                                          child: Text('Cancel appointment'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$doctorName • $treatment',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (date.isNotEmpty || time.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  [date, time]
                                      .where((part) => part.isNotEmpty)
                                      .join(' • '),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                    return Dismissible(
                      key: ValueKey('appt_${a['id'] ?? index}'),
                      background: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        alignment: Alignment.centerLeft,
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              color: Colors.green,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Mark Completed',
                              style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      secondaryBackground: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        alignment: Alignment.centerRight,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              'Details',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.info_outline_rounded,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
                            ),
                          ],
                        ),
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          HapticUtils.medium();
                          final id = int.tryParse(a['id'].toString()) ?? 0;
                          if (id > 0) {
                            await _controller.updateStatus(id, 'Completed');
                          }
                          return false;
                        }
                        HapticUtils.light();
                        if (context.mounted) {
                          AppointmentDialogHelper.showDetailSheet(
                            context,
                            a,
                            _controller,
                          );
                        }
                        return false;
                      },
                      child: card,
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
