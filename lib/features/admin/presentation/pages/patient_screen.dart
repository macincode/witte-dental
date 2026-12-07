import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_patient_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/details_card.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/patientList_management.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';

import '../../../shared/widgets/network_aware_widget.dart';

class PatientScreen extends StatefulWidget {
  const PatientScreen({super.key});

  @override
  State<PatientScreen> createState() => _PatientScreenState();
}

class _PatientScreenState extends State<PatientScreen> {
  final AdminPatientController _patientController = Get.put(
    AdminPatientController(),
  );

  @override
  void initState() {
    super.initState();
    _patientController.getPatientListData();
  }

  void _openPatientDetail(Map<String, dynamic> p) {
    final name = (p['name'] ?? '${p['first_name'] ?? ''} ${p['surname'] ?? ''}')
        .toString()
        .trim();
    final uhid = (p['global_patient_id'] ?? p['patient_reg_no'] ?? 'N/A')
        .toString();
    final isActive = p['status'] == 1;

    HospitalDetailSheet.show(
      context,
      title: name.isNotEmpty ? name : 'Patient',
      subtitle: 'ID: $uhid',
      badge: isActive ? 'Active' : 'Inactive',
      icon: Icons.person_outline_rounded,
      fields: [
        HospitalDetailField(
          label: 'Mobile Number',
          value: (p['phone'] ?? '').toString(),
          icon: Icons.phone_rounded,
        ),
        HospitalDetailField(
          label: 'Email Address',
          value: (p['email'] ?? '').toString(),
          icon: Icons.email_outlined,
        ),
        HospitalDetailField(
          label: 'Age & Gender',
          value: '${p['age'] ?? 'N/A'} yrs • ${p['gender'] ?? 'N/A'}',
          icon: Icons.badge_outlined,
        ),
        HospitalDetailField(
          label: 'UHID / Reg No',
          value: [
            if ((p['global_patient_id'] ?? '').toString().isNotEmpty)
              p['global_patient_id'].toString(),
            if ((p['patient_reg_no'] ?? '').toString().isNotEmpty)
              p['patient_reg_no'].toString(),
          ].join(' • '),
          icon: Icons.qr_code_rounded,
        ),
        HospitalDetailField(
          label: 'Address',
          value: (p['address'] ?? '').toString(),
          icon: Icons.location_on_outlined,
        ),
      ],
      actions: [
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            Get.toNamed(AppConstants.patientListManagement);
          },
          icon: const Icon(Icons.list_alt_rounded, size: 18),
          label: const Text('Open Directory & AI Summary'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return NetworkAwareWidget(
      child: Scaffold(
        drawer: const RoleBasedDrawer(),
        appBar: AppBar(
          title: const Text('Patients'),
          actions: [
            const HospitalThemeAction(),
            IconButton(
              icon: const Icon(Icons.list_alt_rounded),
              tooltip: 'Full Patient Directory',
              onPressed: () => Get.toNamed(AppConstants.patientListManagement),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _patientController.getPatientListData,
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _patientController.getPatientListData,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              DashboardCard.buildHeaderCard(
                context,
                'Patient Management',
                'Register, search UHID records, and review clinical summaries',
                actionButton: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () =>
                          AddPatientHelper.addPatientSheet(context),
                      icon: const Icon(Icons.person_add_rounded, size: 18),
                      label: const Text('Add Patient'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: () =>
                          Get.toNamed(AppConstants.patientListManagement),
                      icon: const Icon(Icons.list_rounded, size: 18),
                      label: const Text('View All'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Obx(() {
                final list = _patientController.adminPatientList;
                final maleCount = list
                    .where(
                      (p) => p['gender']?.toString().toLowerCase() == 'male',
                    )
                    .length;
                final femaleCount = list
                    .where(
                      (p) => p['gender']?.toString().toLowerCase() == 'female',
                    )
                    .length;
                final thirtyDaysAgo = DateTime.now().subtract(
                  const Duration(days: 30),
                );
                final newCount = list.where((p) {
                  if (p['created_at'] == null) return false;
                  try {
                    return DateTime.parse(p['created_at'].toString())
                        .isAfter(thirtyDaysAgo);
                  } catch (_) {
                    return false;
                  }
                }).length;
                final preview = list.take(5).toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 1.05,
                      children: [
                        DashboardCard(
                          title: 'Total Patients',
                          icon: Icons.groups_rounded,
                          count: '${list.length}',
                          onTap: () =>
                              Get.toNamed(AppConstants.patientListManagement),
                        ),
                        DashboardCard(
                          title: 'Male Patients',
                          icon: Icons.male_rounded,
                          count: '$maleCount',
                          accentColor: AppTheme.secondaryColor,
                          onTap: () =>
                              Get.toNamed(AppConstants.patientListManagement),
                        ),
                        DashboardCard(
                          title: 'Female Patients',
                          icon: Icons.female_rounded,
                          count: '$femaleCount',
                          accentColor: AppTheme.tertiaryColor,
                          onTap: () =>
                              Get.toNamed(AppConstants.patientListManagement),
                        ),
                        DashboardCard(
                          title: 'New (30 days)',
                          icon: Icons.person_add_alt_1_rounded,
                          count: '$newCount',
                          accentColor: AppTheme.successColor,
                          onTap: () =>
                              Get.toNamed(AppConstants.patientListManagement),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    HospitalSectionHeader(
                      title: 'Recent Patients',
                      subtitle: 'Tap a patient to inspect demographics & UHID',
                      actionLabel: 'View All',
                      onAction: () =>
                          Get.toNamed(AppConstants.patientListManagement),
                    ),
                    const SizedBox(height: 10),
                    if (_patientController.isLoading.value && list.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (preview.isEmpty)
                      const HospitalEmptyState(
                        icon: Icons.people_outline_rounded,
                        title: 'No patients registered yet',
                      )
                    else
                      ...preview.map((raw) {
                        final p = Map<String, dynamic>.from(raw as Map);
                        final name =
                            (p['name'] ??
                                    '${p['first_name'] ?? ''} ${p['surname'] ?? ''}')
                                .toString()
                                .trim();
                        final uhid =
                            (p['global_patient_id'] ??
                                    p['patient_reg_no'] ??
                                    '')
                                .toString();
                        final initial = name.isNotEmpty
                            ? name[0].toUpperCase()
                            : 'P';

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              onTap: () => _openPatientDetail(p),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              leading: CircleAvatar(
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: 0.12),
                                child: Text(
                                  initial,
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              title: Text(
                                name.isNotEmpty ? name : 'Patient',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${p['phone'] ?? 'No phone'}'
                                '${uhid.isNotEmpty ? ' • $uhid' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                            ),
                          ),
                        );
                      }),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
