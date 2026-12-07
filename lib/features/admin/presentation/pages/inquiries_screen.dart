import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';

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
        drawer: widget.embedded ? null : const RoleBasedDrawer(),
        appBar: AppBar(
          leading: widget.embedded && widget.onOpenDrawer != null
              ? IconButton(
                  tooltip: 'Menu',
                  icon: const Icon(Icons.menu),
                  onPressed: widget.onOpenDrawer,
                )
              : null,
          title: const Text('Inquiries'),
          actions: [
            const HospitalThemeAction(),
            IconButton(
              icon: const Icon(Icons.list_alt_rounded),
              tooltip: 'Full Inquiry List',
              onPressed: () => Get.toNamed(AppConstants.inquiryListManagement),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadData,
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _loadData,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              DashboardCard.buildHeaderCard(
                context,
                'Patient Inquiries',
                'Review incoming questions, follow-ups, and branch triage',
                actionButton: ElevatedButton.icon(
                  onPressed: () =>
                      Get.toNamed(AppConstants.inquiryListManagement),
                  icon: const Icon(Icons.forum_outlined, size: 18),
                  label: const Text('Open Full Inquiry Queue'),
                ),
              ),
              const SizedBox(height: 20),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 1.05,
                  children: [
                    DashboardCard(
                      title: 'Total Inquiries',
                      icon: Icons.all_inbox_rounded,
                      count: '${_inquiries.length}',
                      onTap: () =>
                          Get.toNamed(AppConstants.inquiryListManagement),
                    ),
                    DashboardCard(
                      title: 'Pending Review',
                      icon: Icons.pending_actions_rounded,
                      count: '$pendingCount',
                      accentColor: AppTheme.warningColor,
                      onTap: () =>
                          Get.toNamed(AppConstants.inquiryListManagement),
                    ),
                    DashboardCard(
                      title: 'Processed',
                      icon: Icons.check_circle_rounded,
                      count: '$processedCount',
                      accentColor: AppTheme.successColor,
                      onTap: () =>
                          Get.toNamed(AppConstants.inquiryListManagement),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                HospitalSectionHeader(
                  title: 'Recent Inquiries',
                  subtitle: 'Tap any inquiry to inspect full details',
                  actionLabel: 'View All',
                  onAction: () =>
                      Get.toNamed(AppConstants.inquiryListManagement),
                ),
                const SizedBox(height: 10),
                if (preview.isEmpty)
                  const HospitalEmptyState(
                    icon: Icons.inbox_outlined,
                    title: 'No patient inquiries yet',
                  )
                else
                  ...preview.map((raw) {
                    final item = Map<String, dynamic>.from(raw as Map);
                    final name =
                        '${item['first_name'] ?? ''} ${item['surname'] ?? ''}'
                            .trim();
                    final status = (item[roleField] ?? 'waiting').toString();
                    final badgeLabel = status.toLowerCase() == 'waiting'
                        ? 'Waiting'
                        : 'Processed';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          onTap: () => _openDetail(item),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.12),
                            child: Icon(
                              Icons.support_agent_rounded,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          title: Text(
                            name.isNotEmpty ? name : 'Patient',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            (item['enquiry'] ?? 'No message').toString(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: HospitalStatusBadge(label: badgeLabel),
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
