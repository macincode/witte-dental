import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';

class InquirylistManagement extends StatefulWidget {
  const InquirylistManagement({super.key});

  @override
  State<InquirylistManagement> createState() => _InquirylistManagementState();
}

class _InquirylistManagementState extends State<InquirylistManagement> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  List<dynamic> _inquiries = [];
  bool _loading = true;
  String _search = '';
  String _statusFilter = 'All';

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
      return matchesSearch && matchesFilter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inquiry List'),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadData,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: HospitalSearchField(
              hintText: 'Search by patient name, mobile, or message...',
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: 3,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                const opts = ['All', 'Waiting', 'Processed'];
                final label = opts[idx];
                return ChoiceChip(
                  label: Text(label),
                  selected: _statusFilter == label,
                  onSelected: (_) => setState(() => _statusFilter = label),
                );
              },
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

                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _openDetail(item),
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
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall,
                                        ),
                                      ),
                                      HospitalStatusBadge(
                                        label: isWaiting
                                            ? 'Waiting'
                                            : 'Processed',
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Phone: ${item['phone'] ?? 'N/A'} • ${item['date'] ?? ''}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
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
                                      child: OutlinedButton.icon(
                                        onPressed: () => _markProcessed(item),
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
