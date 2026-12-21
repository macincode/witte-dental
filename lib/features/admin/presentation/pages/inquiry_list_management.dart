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
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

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

  Future<void> _showDateSheet() async {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final sheetBg = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final cardBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.4);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: sheetBg,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Filter by Date Range',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              for (final opt in const ['All Time', 'Today', '7 Days', '30 Days'])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: _dateFilter == opt
                        ? scheme.primary.withValues(alpha: 0.12)
                        : cardBg,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: () => Navigator.of(ctx).pop(opt),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: _dateFilter == opt
                              ? scheme.primary
                              : borderColor,
                        ),
                      ),
                      leading: Icon(
                        _dateFilter == opt
                            ? Icons.check_circle_rounded
                            : Icons.calendar_today_outlined,
                        size: 19,
                        color: _dateFilter == opt
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      title: Text(
                        opt,
                        style: TextStyle(
                          fontWeight: _dateFilter == opt
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _dateFilter == opt
                              ? scheme.primary
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      HapticUtils.selection();
      setState(() => _dateFilter = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleField = '${_roleKey()}_status';
    final waitingTotal = _inquiries
        .where(
          (i) =>
              (i[roleField] ?? 'waiting').toString().toLowerCase() == 'waiting',
        )
        .length;
    final processedTotal = _inquiries.length - waitingTotal;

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
    final containerHigh = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.55);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final hasFilters =
        _statusFilter != 'All' ||
        _dateFilter != 'All Time' ||
        _search.isNotEmpty;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Inquiry List',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              _auth.isDoctor
                  ? 'Doctor Inquiry Triage Queue'
                  : 'Patient Triage Queue',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
        actions: [
          AppBarActionButton(
            icon: Icons.date_range_rounded,
            tooltip: 'Filter Date Range',
            isAccent: _dateFilter != 'All Time',
            onPressed: () {
              HapticUtils.light();
              _showDateSheet();
            },
          ),
          // Preserved Refresh action for reuse (with theme_aware_app_bar import):
          // const SizedBox(width: 8),
          // AppBarActionButton(
          //   icon: Icons.refresh_rounded,
          //   tooltip: 'Refresh',
          //   onPressed: () {
          //     HapticUtils.light();
          //     _loadData();
          //   },
          // ),
          const SizedBox(width: 12),
        ],
      ),
      body: RefreshIndicator(
        color: scheme.primary,
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            Row(
              children: [
                for (final stat in [
                  ('Total', _inquiries.length, scheme.primary),
                  ('Pending', waitingTotal, AppTheme.warningColor),
                  ('Reviewed', processedTotal, AppTheme.successColor),
                ])
                  Expanded(
                    child: Container(
                      margin: EdgeInsets.only(
                        right: stat.$1 == 'Reviewed' ? 0 : 8,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          Text(
                            '${stat.$2}',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: stat.$3,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            stat.$1,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: HospitalSearchField(
                    controller: _searchController,
                    hintText: 'Search patient name, mobile, or message...',
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _showDateSheet,
                  child: Container(
                    height: 46,
                    width: 46,
                    decoration: BoxDecoration(
                      color: _dateFilter != 'All Time'
                          ? scheme.primary
                          : containerHigh,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _dateFilter != 'All Time'
                            ? scheme.primary
                            : borderColor,
                      ),
                    ),
                    child: Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: _dateFilter != 'All Time'
                          ? Colors.white
                          : scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...['All', 'Waiting', 'Processed'].map((label) {
                    final selected = _statusFilter == label;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: selected,
                        showCheckmark: false,
                        backgroundColor: containerHigh,
                        selectedColor: scheme.primary.withValues(alpha: 0.14),
                        side: BorderSide(
                          color: selected ? scheme.primary : borderColor,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: selected ? scheme.primary : scheme.onSurface,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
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
                      backgroundColor: containerHigh,
                      side: BorderSide(color: borderColor),
                      onDeleted: () => setState(() => _dateFilter = 'All Time'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 28,
                ),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: HospitalEmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'No inquiries match your filter',
                  subtitle: hasFilters
                      ? 'Reset active search or date filters to view all inquiries.'
                      : 'Incoming patient enquiries will show up here.',
                  action: hasFilters
                      ? OutlinedButton.icon(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _search = '';
                              _statusFilter = 'All';
                              _dateFilter = 'All Time';
                            });
                          },
                          icon: const Icon(Icons.filter_alt_off_rounded, size: 17),
                          label: const Text('Reset Filters'),
                        )
                      : null,
                ),
              )
            else ...[
              HospitalSectionHeader(
                title: 'Queue (${filtered.length})',
                subtitle: 'Tap to inspect message or mark reviewed',
              ),
              const SizedBox(height: 10),
              for (var idx = 0; idx < filtered.length; idx++) ...[
                _buildQueueCard(
                  context,
                  item: Map<String, dynamic>.from(filtered[idx] as Map),
                  roleField: roleField,
                  cardColor: cardColor,
                  borderColor: borderColor,
                ),
                if (idx < filtered.length - 1) const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQueueCard(
    BuildContext context, {
    required Map<String, dynamic> item,
    required String roleField,
    required Color cardColor,
    required Color borderColor,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = '${item['first_name'] ?? ''} ${item['surname'] ?? ''}'.trim();
    final isWaiting =
        (item[roleField] ?? 'waiting').toString().toLowerCase() == 'waiting';

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticUtils.light();
          _openDetail(item);
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.support_agent_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isNotEmpty ? name : 'Patient',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item['phone'] ?? 'N/A'} • ${item['date'] ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  HospitalStatusBadge(
                    label: isWaiting ? 'Waiting' : 'Processed',
                    color: isWaiting
                        ? AppTheme.warningColor
                        : AppTheme.successColor,
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                (item['enquiry'] ?? '').toString(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface,
                ),
              ),
              if (isWaiting) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      HapticUtils.medium();
                      _markProcessed(item);
                    },
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text('Mark Reviewed'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
