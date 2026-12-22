import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

import '../../../shared/widgets/network_aware_widget.dart';

class InquiryScreen extends StatefulWidget {
  const InquiryScreen({super.key, this.embedded = false, this.onOpenDrawer});

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<InquiryScreen> createState() => _InquiryScreenState();
}

class _InquiryScreenState extends State<InquiryScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  List<dynamic> _inquiries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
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
    } catch (_) {
      // Gracefully keep empty list
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markReviewed(Map<String, dynamic> item) async {
    final rawId = item['notification_id'] ?? item['id'];
    final notifId = int.tryParse('${rawId ?? ''}');
    if (notifId == null || notifId <= 0) return;
    try {
      final res = await _api.post(
        ApiEndpoints.changeNotificationStatus,
        data: {
          'role': _roleKey(),
          'id': _auth.currentUser?.id ?? 0,
          'notification_id': notifId,
        },
        options: Options(
          validateStatus: (s) => s != null && s <= 599,
          extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
        ),
      );
      if ((res.statusCode ?? 500) >= 400) {
        Get.snackbar(
          'Update Failed',
          'Could not update inquiry status (HTTP ${res.statusCode}).',
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }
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
              await _markReviewed(item);
            },
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Mark Reviewed'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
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
    final roleField = '${_roleKey()}_status';
    final pendingCount = _inquiries
        .where(
          (i) =>
              (i[roleField] ?? 'waiting').toString().toLowerCase() == 'waiting',
        )
        .length;
    final processedCount = _inquiries.length - pendingCount;
    final preview = _inquiries.take(5).toList();

    return NetworkAwareWidget(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        drawer: widget.embedded ? null : RoleBasedDrawer.forScreen(context),
        appBar: AppBar(
          backgroundColor: cardColor,
          surfaceTintColor: Colors.transparent,
          leadingWidth: AppLogoDrawerButton.barLeadingWidth,
          titleSpacing: AppLogoDrawerButton.barTitleSpacing,
          leading: widget.embedded
              ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
              : AppLogoDrawerButton.auto(context),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Inquiries',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                _auth.isDoctor
                    ? 'Doctor Triage & Follow-Up'
                    : 'Triage & Follow-Up',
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
              icon: Icons.list_alt_rounded,
              tooltip: 'Full Inquiry List',
              isAccent: true,
              onPressed: () {
                HapticUtils.light();
                Get.toNamed(AppConstants.inquiryListManagement);
              },
            ),
            if (widget.embedded) ...[
              const SizedBox(width: 8),
              const AppBarNotificationButton(),
            ],
            // Preserved Refresh action for reuse:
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              DashboardCard.buildHeaderCard(
                context,
                'Patient Inquiries',
                'Review incoming questions, follow-ups, and branch triage',
                actionButton: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0F172A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    HapticUtils.light();
                    Get.toNamed(AppConstants.inquiryListManagement);
                  },
                  icon: const Icon(Icons.forum_outlined, size: 18),
                  label: const Text(
                    'Open Full Inquiry Queue',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                DashboardCard.buildCountGrid([
                  DashboardCard(
                    title: 'Total Inquiries',
                    icon: Icons.all_inbox_rounded,
                    count: '${_inquiries.length}',
                    onTap: () => Get.toNamed(
                      AppConstants.inquiryListManagement,
                      arguments: const {'statusFilter': 'All'},
                    ),
                  ),
                  DashboardCard(
                    title: 'Pending Review',
                    icon: Icons.pending_actions_rounded,
                    count: '$pendingCount',
                    accentColor: AppTheme.warningColor,
                    onTap: () => Get.toNamed(
                      AppConstants.inquiryListManagement,
                      arguments: const {'statusFilter': 'Waiting'},
                    ),
                  ),
                  DashboardCard(
                    title: 'Processed',
                    icon: Icons.check_circle_rounded,
                    count: '$processedCount',
                    accentColor: AppTheme.successColor,
                    onTap: () => Get.toNamed(
                      AppConstants.inquiryListManagement,
                      arguments: const {'statusFilter': 'Processed'},
                    ),
                  ),
                ]),
                const SizedBox(height: 18),
                HospitalSectionHeader(
                  title: 'Recent Inquiries',
                  subtitle: 'Tap any inquiry to inspect full details',
                  actionLabel: 'View All',
                  onAction: () =>
                      Get.toNamed(AppConstants.inquiryListManagement),
                ),
                const SizedBox(height: 10),
                if (preview.isEmpty)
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
                    child: const HospitalEmptyState(
                      icon: Icons.inbox_outlined,
                      title: 'No patient inquiries yet',
                      subtitle: 'New patient enquiries submitted via clinic channels appear here.',
                    ),
                  )
                else
                  ...preview.map((raw) {
                    final item = Map<String, dynamic>.from(raw as Map);
                    final name =
                        '${item['first_name'] ?? ''} ${item['surname'] ?? ''}'
                            .trim();
                    final status = (item[roleField] ?? 'waiting').toString();
                    final isWaiting = status.toLowerCase() == 'waiting';
                    final badgeLabel = isWaiting ? 'Waiting' : 'Processed';
                    final phone = (item['phone'] ?? '').toString().trim();
                    final msg = (item['enquiry'] ?? 'No message').toString();

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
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
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: scheme.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.support_agent_rounded,
                                    color: scheme.primary,
                                    size: 21,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              name.isNotEmpty
                                                  ? name
                                                  : 'Patient',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          HospitalStatusBadge(
                                            label: badgeLabel,
                                            color: isWaiting
                                                ? AppTheme.warningColor
                                                : AppTheme.successColor,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        phone.isNotEmpty
                                            ? '$phone • $msg'
                                            : msg,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 19,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
