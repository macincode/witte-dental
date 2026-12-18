import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';

class InquirylistManagement extends StatefulWidget {
  const InquirylistManagement({super.key});

  @override
  State<InquirylistManagement> createState() => _InquirylistManagementState();
}

class _InquirylistManagementState extends State<InquirylistManagement> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final TextEditingController _searchController = TextEditingController();
  List<dynamic> _inquiries = [];
  bool _loading = true;
  String _search = '';
  String _statusFilter = 'All';
  String _dateFilter = 'All Time'; // All Time | Today | 7 Days | 30 Days

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map) {
      final sf = args['statusFilter']?.toString().trim();
      if (sf != null && sf.isNotEmpty) {
        _statusFilter = sf;
      }
      final df = args['dateFilter']?.toString().trim();
      if (df != null && df.isNotEmpty) {
        _dateFilter = df;
      }
      final sq = args['searchQuery']?.toString().trim();
      if (sq != null && sq.isNotEmpty) {
        _search = sq;
        _searchController.text = sq;
      }
    }
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _roleKey() {
    if (_auth.isDoctor) return 'doctor';
    if (_auth.isStaff && !_auth.isAdminStaff) return 'staff';
    return 'admin';
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await _api.post(
        ApiEndpoints.getEnquiryList,
        data: {'role': _roleKey(), 'id': _auth.currentUser?.id ?? 0},
      );
      if (mounted && res.data is Map) {
        final raw = res.data['notifications'] ?? res.data['data'] ?? [];
        setState(() {
          _inquiries = raw is List ? raw : [];
        });
      }
    } catch (e) {
      Get.snackbar('Error', e.toString(), snackPosition: SnackPosition.BOTTOM);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markProcessed(Map<String, dynamic> item) async {
    final notifId = item['notification_id'] ?? item['id'];
    try {
      await _api.post(
        ApiEndpoints.changeNotificationStatus,
        data: {
          'role': _roleKey(),
          'id': _auth.currentUser?.id ?? 0,
          'notification_id': notifId,
        },
      );
      Get.snackbar(
        'Updated',
        'Inquiry marked as reviewed',
        snackPosition: SnackPosition.BOTTOM,
      );
      await _loadData();
    } catch (e) {
      Get.snackbar('Error', e.toString(), snackPosition: SnackPosition.BOTTOM);
    }
  }

  void _openDetail(Map<String, dynamic> item) {
    final name = '${item['first_name'] ?? ''} ${item['surname'] ?? ''}'.trim();
    final roleField = '${_roleKey()}_status';
    final status = (item[roleField] ?? 'waiting').toString();
    final isWaiting = status.toLowerCase() == 'waiting';

    HospitalDetailSheet.show(
      context,
      title: name.isNotEmpty ? name : 'Patient Inquiry',
      subtitle: (item['date'] ?? 'Recent').toString(),
      badge: isWaiting ? 'Waiting' : 'Processed',
      icon: Icons.support_agent_rounded,
      fields: [
        HospitalDetailField(
          label: 'Mobile Number',
          value: (item['phone'] ?? 'N/A').toString(),
          icon: Icons.phone_rounded,
        ),
        HospitalDetailField(
          label: 'Admin Status',
          value: (item['admin_status'] ?? 'waiting').toString(),
          icon: Icons.admin_panel_settings_outlined,
        ),
        HospitalDetailField(
          label: 'Doctor Status',
          value: (item['doctor_status'] ?? 'waiting').toString(),
          icon: Icons.medical_services_outlined,
        ),
        HospitalDetailField(
          label: 'Staff Status',
          value: (item['staff_status'] ?? 'waiting').toString(),
          icon: Icons.badge_outlined,
        ),
      ],
      notesTitle: 'Patient Message',
      notes: (item['enquiry'] ?? '').toString(),
      actions: [
        if (isWaiting)
          FilledButton.icon(
            onPressed: () async {
              Navigator.of(context).pop();
              await _markProcessed(item);
            },
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Mark Reviewed'),
          ),
      ],
    );
  }

  bool _matchesDateFilter(Map item) {
    if (_dateFilter == 'All Time') return true;
    final raw = (item['date'] ?? item['created_at'] ?? '').toString().trim();
    if (raw.isEmpty) return false;
    final parsed = DateTime.tryParse(raw.split(' ').first);
    if (parsed == null) return false;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final diffDays = todayStart
        .difference(DateTime(parsed.year, parsed.month, parsed.day))
        .inDays;
    switch (_dateFilter) {
      case 'Today':
        return diffDays == 0;
      case '7 Days':
        return diffDays >= 0 && diffDays <= 7;
      case '30 Days':
        return diffDays >= 0 && diffDays <= 30;
      default:
        return true;
    }
  }

  void _showDateMenu() {
    showMenu<String>(
      context: context,
      position: const RelativeRect.fromLTRB(120, 120, 16, 0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      items: const ['All Time', 'Today', '7 Days', '30 Days']
          .map((opt) => PopupMenuItem<String>(value: opt, child: Text(opt)))
          .toList(),
    ).then((picked) {
      if (picked != null && mounted) {
        setState(() => _dateFilter = picked);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final roleField = '${_roleKey()}_status';
    final filtered = _inquiries.where((raw) {
      final item = raw as Map;
      final name = '${item['first_name'] ?? ''} ${item['surname'] ?? ''}'
          .toLowerCase();
      final phone = (item['phone'] ?? '').toString().toLowerCase();
      final msg = (item['enquiry'] ?? '').toString().toLowerCase();
      final q = _search.toLowerCase();
      final isWaiting =
          (item[roleField] ?? 'waiting').toString().toLowerCase() == 'waiting';

      final matchesSearch =
          q.isEmpty || name.contains(q) || phone.contains(q) || msg.contains(q);
      final matchesFilter =
          _statusFilter == 'All' ||
          (_statusFilter == 'Waiting' && isWaiting) ||
          (_statusFilter == 'Processed' && !isWaiting);
      return matchesSearch && matchesFilter && _matchesDateFilter(item);
    }).toList();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Inquiry List'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
        // Preserved Refresh action for reuse (with theme_aware_app_bar import):
        // actions: [
        //   AppBarActionButton(
        //     icon: Icons.refresh_rounded,
        //     tooltip: 'Refresh',
        //     onPressed: () {
        //       HapticUtils.light();
        //       _loadData();
        //     },
        //   ),
        //   const SizedBox(width: 12),
        // ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: HospitalSearchField(
                    controller: _searchController,
                    hintText: 'Search by patient name, mobile, or message...',
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                const SizedBox(width: 10),
                PopupMenuButton<String>(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  icon: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        Icons.tune_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'status_all',
                      child: Text('All Statuses'),
                    ),
                    const PopupMenuItem(
                      value: 'status_waiting',
                      child: Text('Pending Review (Waiting)'),
                    ),
                    const PopupMenuItem(
                      value: 'status_processed',
                      child: Text('Processed Only'),
                    ),
                    const PopupMenuItem(
                      value: 'date_range',
                      child: Text('Filter by Date Range'),
                    ),
                    if (_statusFilter != 'All' || _dateFilter != 'All Time')
                      PopupMenuItem(
                        value: 'clear',
                        child: Text(
                          'Clear All Filters',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                  onSelected: (val) {
                    if (val == 'date_range') {
                      _showDateMenu();
                      return;
                    }
                    setState(() {
                      if (val == 'status_all') _statusFilter = 'All';
                      if (val == 'status_waiting') _statusFilter = 'Waiting';
                      if (val == 'status_processed') {
                        _statusFilter = 'Processed';
                      }
                      if (val == 'clear') {
                        _statusFilter = 'All';
                        _dateFilter = 'All Time';
                      }
                    });
                  },
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                ...['All', 'Waiting', 'Processed'].map((label) {
                  final selected = _statusFilter == label;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      showCheckmark: false,
                      backgroundColor: cardColor,
                      selectedColor: scheme.primary.withValues(alpha: 0.14),
                      side: BorderSide(
                        color: selected ? scheme.primary : borderColor,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      onSelected: (_) {
                        HapticUtils.selection();
                        setState(() => _statusFilter = label);
                      },
                    ),
                  );
                }),
                if (_dateFilter != 'All Time')
                  InputChip(
                    label: Text(_dateFilter),
                    onDeleted: () => setState(() => _dateFilter = 'All Time'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? const HospitalEmptyState(
                    icon: Icons.inbox_outlined,
                    title: 'No inquiries match your filter',
                  )
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final item = Map<String, dynamic>.from(
                          filtered[idx] as Map,
                        );
                        final name =
                            '${item['first_name'] ?? ''} ${item['surname'] ?? ''}'
                                .trim();
                        final isWaiting =
                            (item[roleField] ?? 'waiting')
                                .toString()
                                .toLowerCase() ==
                            'waiting';

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: borderColor),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                HapticUtils.light();
                                _openDetail(item);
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
                                            name.isNotEmpty ? name : 'Patient',
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        HospitalStatusBadge(
                                          label: isWaiting
                                              ? 'Waiting'
                                              : 'Processed',
                                          color: isWaiting
                                              ? AppTheme.warningColor
                                              : AppTheme.successColor,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Phone: ${item['phone'] ?? 'N/A'} • ${item['date'] ?? ''}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      (item['enquiry'] ?? '').toString(),
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (isWaiting) ...[
                                      const SizedBox(height: 10),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: FilledButton.tonalIcon(
                                          style: FilledButton.styleFrom(
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          onPressed: () {
                                            HapticUtils.medium();
                                            _markProcessed(item);
                                          },
                                          icon: const Icon(
                                            Icons.check_rounded,
                                            size: 16,
                                          ),
                                          label: const Text('Mark Reviewed'),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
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
