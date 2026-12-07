import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';

import '../../../shared/widgets/network_aware_widget.dart';

class InquiryScreen extends StatefulWidget {
  const InquiryScreen({super.key});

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

    return NetworkAwareWidget(
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Inquiries'),
          actions: [
            IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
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
                'Manage and track patient inquiries and follow-ups',
              ),
              const SizedBox(height: 24),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  children: [
                    DashboardCard(
                      title: 'Total Inquiries',
                      icon: Icons.all_inbox,
                      count: '${_inquiries.length}',
                      onTap: () {
                        Get.toNamed(AppConstants.inquiryListManagement);
                      },
                    ),
                    DashboardCard(
                      title: 'Pending',
                      icon: Icons.pending_actions,
                      count: '$pendingCount',
                      onTap: () {
                        Get.toNamed(AppConstants.inquiryListManagement);
                      },
                    ),
                    DashboardCard(
                      title: 'Processed',
                      icon: Icons.check_circle,
                      count: '$processedCount',
                      onTap: () {
                        Get.toNamed(AppConstants.inquiryListManagement);
                      },
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
