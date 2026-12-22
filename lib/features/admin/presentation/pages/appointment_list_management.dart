import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/core/utils/treatment_formatter.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_appointment_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/appointment_screen.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/app_avatar.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

class AppointmentlistManagement extends StatefulWidget {
  const AppointmentlistManagement({super.key});

  @override
  State<AppointmentlistManagement> createState() =>
      _AppointmentlistManagementState();
}

class _AppointmentlistManagementState extends State<AppointmentlistManagement> {
  late final AdminAppointmentController _controller =
      Get.isRegistered<AdminAppointmentController>()
      ? Get.find<AdminAppointmentController>()
      : Get.put(AdminAppointmentController());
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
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

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  void _clearFilters() {
    HapticUtils.light();
    _searchController.clear();
    _searchQuery.value = '';
    _statusFilter.value = 'All';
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: pureDark
            ? AppTheme.pureDarkSurfaceColor
            : scheme.surface,
        title: const Text('Appointments List'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color:
                (pureDark
                        ? AppTheme.pureDarkBorderColor
                        : scheme.outlineVariant)
                    .withValues(alpha: 0.65),
          ),
        ),
        actions: [
          // Preserved Refresh action for reuse:
          // AppBarActionButton(
          //   icon: Icons.refresh_rounded,
          //   tooltip: 'Refresh',
          //   onPressed: () {
          //     HapticUtils.light();
          //     _load();
          //   },
          // ),
          // const SizedBox(width: 8),
          AppBarActionButton(
            icon: Icons.add_rounded,
            tooltip: 'Book Appointment',
            isAccent: true,
            onPressed: () {
              HapticUtils.light();
              AppointmentDialogHelper.showBookingOptions(context);
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                Obx(() {
                  final hasQuery = _searchQuery.value.isNotEmpty;
                  return TextField(
                    controller: _searchController,
                    onChanged: (v) => _searchQuery.value = v,
                    decoration: InputDecoration(
                      hintText: 'Search patient, doctor, treatment, or ID...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                      fillColor: pureDark
                          ? AppTheme.pureDarkBackgroundColor
                          : (isDark
                                ? scheme.surfaceContainerHighest
                                : AppTheme.lightThemeBackgroundColor.withValues(
                                    alpha: 0.7,
                                  )),
                      suffixIcon: hasQuery
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                _searchQuery.value = '';
                              },
                            )
                          : null,
                    ),
                  );
                }),
                const SizedBox(height: 10),
                SizedBox(
                  height: 38,
                  child: Obx(() {
                    final activeFilter = _statusFilter.value;
                    return ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: statuses.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final s = statuses[idx];
                        final selected = activeFilter == s;
                        return ChoiceChip(
                          label: Text(s),
                          selected: selected,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) {
                            HapticUtils.selection();
                            _statusFilter.value = s;
                          },
                        );
                      },
                    );
                  }),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: pureDark
                ? AppTheme.pureDarkBorderColor
                : scheme.outlineVariant,
          ),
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

              final hasActiveFilters =
                  _searchQuery.value.isNotEmpty || _statusFilter.value != 'All';

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    child: Row(
                      children: [
                        Text(
                          '${items.length} ${items.length == 1 ? 'appointment' : 'appointments'}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (_statusFilter.value != 'All') ...[
                          const SizedBox(width: 8),
                          HospitalStatusBadge(label: _statusFilter.value),
                        ],
                        const Spacer(),
                        if (hasActiveFilters)
                          TextButton.icon(
                            onPressed: _clearFilters,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.close_rounded, size: 15),
                            label: const Text('Reset'),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: items.isEmpty
                        ? RefreshIndicator(
                            onRefresh: () async {
                              HapticUtils.medium();
                              await _load();
                            },
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                const SizedBox(height: 60),
                                HospitalEmptyState(
                                  icon: Icons.event_busy_outlined,
                                  title: 'No appointments found',
                                  subtitle: 'Try adjusting your search or status filter.',
                                  action: hasActiveFilters
                                      ? OutlinedButton.icon(
                                          onPressed: _clearFilters,
                                          icon: const Icon(
                                            Icons.filter_alt_off_rounded,
                                            size: 18,
                                          ),
                                          label: const Text('Clear Filters'),
                                        )
                                      : null,
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () async {
                              HapticUtils.medium();
                              await _load();
                            },
                            child: ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: items.length,
                              itemBuilder: (context, index) {
                                final a = Map<String, dynamic>.from(
                                  items[index] as Map,
                                );
                                return _buildAppointmentCard(
                                  context,
                                  a,
                                  index: index,
                                  isDark: isDark,
                                  pureDark: pureDark,
                                );
                              },
                            ),
                          ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildAppointmentCard(
    BuildContext context,
    Map<String, dynamic> a, {
    required int index,
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final patientName =
        '${a['patient_first_name'] ?? ''} ${a['patient_sur_name'] ?? a['patient_surname'] ?? ''}'
            .trim();
    final doctorName = formatDoctorName(
      a['doctor_name'] ?? a['doctor_first_name'],
    );
    final apptCode = (a['appointment_id'] ?? a['id'] ?? '').toString();
    final status = (a['appointment_status'] ?? 'Open').toString();
    final statusTone = AppTheme.statusColor(status);
    final date = formatAppointmentDate(a['appointment_date']);
    final time = (a['appointment_time'] ?? '').toString().trim();
    final treatment = formatTreatmentSummary(a);
    final scheduleLabel = [date, time].where((p) => p.isNotEmpty).join(' • ');

    final card = Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.light();
            AppointmentDialogHelper.showDetailSheet(context, a, _controller);
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: pureDark
                    ? AppTheme.pureDarkBorderColor
                    : scheme.outlineVariant,
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: statusTone,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AppAvatar(
                                imageUrl: (a['image'] ?? a['patient_image'])
                                    ?.toString(),
                                name: patientName.isNotEmpty
                                    ? patientName
                                    : apptCode,
                                size: 38,
                                enablePreview: true,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      patientName.isNotEmpty
                                          ? patientName
                                          : apptCode,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14.5,
                                          ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (patientName.isNotEmpty &&
                                        apptCode.isNotEmpty) ...[
                                      const SizedBox(height: 1),
                                      Text(
                                        'ID: $apptCode',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              HospitalStatusBadge(label: status),
                              PopupMenuButton<String>(
                                tooltip: 'Update Status',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                icon: Icon(
                                  Icons.more_vert_rounded,
                                  size: 20,
                                  color: scheme.onSurfaceVariant,
                                ),
                                onSelected: (newStatus) =>
                                    _handleStatusUpdate(context, a, newStatus),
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
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: pureDark
                                  ? AppTheme.pureDarkBackgroundColor
                                  : scheme.surfaceContainerHighest.withValues(
                                      alpha: isDark ? 0.5 : 0.45,
                                    ),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.medical_services_outlined,
                                      size: 13.5,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        doctorName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: scheme.onSurface,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (treatment.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.healing_outlined,
                                        size: 13.5,
                                        color: AppTheme.tealAccent,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          treatment,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if (scheduleLabel.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 13,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          scheduleLabel,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
          color: AppTheme.successColor.withValues(alpha: isDark ? 0.22 : 0.14),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: AppTheme.successColor),
            SizedBox(width: 8),
            Text(
              'Mark Completed',
              style: TextStyle(
                color: AppTheme.successColor,
                fontWeight: FontWeight.w700,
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
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'Details',
              style: TextStyle(
                color: scheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.info_outline_rounded, color: scheme.onPrimaryContainer),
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
          AppointmentDialogHelper.showDetailSheet(context, a, _controller);
        }
        return false;
      },
      child: card,
    );
  }

  Future<void> _handleStatusUpdate(
    BuildContext context,
    Map<String, dynamic> a,
    String newStatus,
  ) async {
    HapticUtils.selection();
    final id = int.tryParse(a['id'].toString()) ?? 0;
    if (id <= 0) return;
    if (newStatus == 'Reschedule') {
      AppointmentDialogHelper.showRescheduleSheet(context, a, _controller);
      return;
    }
    if (newStatus == 'Cancel') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Cancel appointment?'),
          content: const Text(
            'This will mark the general appointment as cancelled. '
            'Appointments with a payment recorded or payment in progress '
            'must be resolved first.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep appointment'),
            ),
            FilledButton.tonal(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Cancel appointment'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await _controller.updateStatus(id, newStatus);
  }
}
