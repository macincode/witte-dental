import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../dashboard/presentation/screens/hospital_dashboard_screen.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class HospitalBranchesScreen extends StatefulWidget {
  const HospitalBranchesScreen({super.key});

  @override
  State<HospitalBranchesScreen> createState() => _HospitalBranchesScreenState();
}

class _HospitalBranchesScreenState extends State<HospitalBranchesScreen> {
  final AuthController _auth = Get.find<AuthController>();
  String _search = '';

  Future<void> _refresh() => _auth.loadAdminDashboard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Hospital Branches'),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refresh,
          ),
        ],
      ),
      body: Obx(() {
        final adminDashboard = _auth.adminDashboard;
        final dashboardHospitals = adminDashboard?.data.hospitals ?? [];
        final rawList = dashboardHospitals.isNotEmpty
            ? dashboardHospitals
            : _auth.availableHospitals;

        final hospitals = rawList.where((h) {
          if (_search.trim().isEmpty) return true;
          final q = _search.trim().toLowerCase();
          final name = h is Map
              ? (h['name'] ?? '').toString()
              : (h as dynamic).name.toString();
          final code = h is Map
              ? (h['code'] ?? '').toString()
              : ((h as dynamic).code ?? '').toString();
          return name.toLowerCase().contains(q) ||
              code.toLowerCase().contains(q);
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: HospitalSearchField(
                hintText: 'Search hospital branch or code...',
                onChanged: (v) => setState(() => _search = v),
              ),
            ),
            Expanded(
              child: _auth.isLoading && hospitals.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : hospitals.isEmpty
                  ? const HospitalEmptyState(
                      icon: Icons.domain_disabled_rounded,
                      title: 'No hospital branches found',
                    )
                  : RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        itemCount: hospitals.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final h = hospitals[index];
                          final int id;
                          final String name;
                          final String code;
                          final String location;
                          final bool isMain;

                          if (h is Map) {
                            id = int.tryParse(h['id'].toString()) ?? 0;
                            name = (h['name'] ?? 'Hospital').toString();
                            code = (h['code'] ?? '').toString();
                            isMain = h['is_main'] == true || h['is_main'] == 1;
                            final addr = h['address'];
                            if (addr is Map) {
                              location = [addr['city'], addr['state']]
                                  .where((e) => e != null && '$e'.isNotEmpty)
                                  .join(', ');
                            } else {
                              location = (addr ?? '').toString();
                            }
                          } else {
                            final dyn = h as dynamic;
                            id = int.tryParse(dyn.id.toString()) ?? 0;
                            name = dyn.name.toString();
                            code = (dyn.code ?? '').toString();
                            isMain = dyn.isMain == true;
                            final addr = dyn.address;
                            if (addr is Map) {
                              location = [addr['city'], addr['state']]
                                  .where((e) => e != null && '$e'.isNotEmpty)
                                  .join(', ');
                            } else {
                              location = '';
                            }
                          }

                          final isActiveBranch = _auth.activeHospitalId == id;

                          return Card(
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(14),
                              onTap: () async {
                                final switched = await _auth.switchHospital(
                                  h is Map
                                      ? Map<String, dynamic>.from(h)
                                      : {
                                          'id': id,
                                          'name': name,
                                          'code': code,
                                          'is_main': isMain,
                                        },
                                );
                                if (!switched) return;
                                await Get.to(
                                  () => HospitalDashboardScreen(
                                    hospitalId: id,
                                    hospitalName: name,
                                  ),
                                );
                              },
                              leading: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.local_hospital_rounded,
                                  color: scheme.primary,
                                ),
                              ),
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (isMain) ...[
                                    const SizedBox(width: 6),
                                    const HospitalStatusBadge(label: 'MAIN'),
                                  ],
                                ],
                              ),
                              subtitle: Text(
                                [
                                  if (location.isNotEmpty) location,
                                  if (code.isNotEmpty) 'Code: $code',
                                  if (isActiveBranch) 'Active Branch',
                                ].join(' • '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 16,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        );
      }),
    );
  }
}
