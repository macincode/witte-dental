import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';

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
      await _loadData();
    } catch (e) {
      Get.snackbar('Error', e.toString(), snackPosition: SnackPosition.BOTTOM);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _inquiries.where((raw) {
      final item = raw as Map;
      final name = '${item['first_name'] ?? ''} ${item['surname'] ?? ''}'
          .toLowerCase();
      final phone = (item['phone'] ?? '').toString().toLowerCase();
      final msg = (item['enquiry'] ?? '').toString().toLowerCase();
      final q = _search.toLowerCase();
      return q.isEmpty ||
          name.contains(q) ||
          phone.contains(q) ||
          msg.contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Inquiry List'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search by patient name, mobile, or message...',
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
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? const Center(child: Text('No inquiries found'))
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final item = Map<String, dynamic>.from(
                          filtered[idx] as Map,
                        );
                        final name =
                            '${item['first_name'] ?? ''} ${item['surname'] ?? ''}'
                                .trim();
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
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
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      (item['date'] ?? '').toString(),
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text('Phone: ${item['phone'] ?? 'N/A'}'),
                                const SizedBox(height: 6),
                                Text((item['enquiry'] ?? '').toString()),
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _markProcessed(item),
                                    icon: const Icon(Icons.check, size: 16),
                                    label: const Text('Mark Reviewed'),
                                  ),
                                ),
                              ],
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
