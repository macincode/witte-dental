import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../payments/razorpay_payment_helper.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class MembershipsScreen extends StatefulWidget {
  const MembershipsScreen({super.key, this.patientId});

  final dynamic patientId;

  @override
  State<MembershipsScreen> createState() => _MembershipsScreenState();
}

class _MembershipsScreenState extends State<MembershipsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final PageController _planPageController = PageController(
    viewportFraction: 0.90,
  );

  int _activePlanPage = 0;
  bool _loading = true;
  dynamic _selectedAdminPatientId;
  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _memberships = [];
  List<Map<String, dynamic>> _patients = [];
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) {
        _selectedAdminPatientId = null;
        unawaited(_loadAll());
      }
    });
    _loadAll();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    _planPageController.dispose();
    super.dispose();
  }

  bool get _canManagePlans =>
      _auth.isSuperAdmin || _auth.isAdmin || _auth.isStaff;

  dynamic get _effectivePatientId {
    if (widget.patientId != null) return widget.patientId;
    if (_auth.isPatient) {
      return _auth.selectedMember?['id'] ?? _auth.currentUser?.id;
    }
    return _selectedAdminPatientId;
  }

  bool _isPureDark(BuildContext context) {
    return (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final isClinic = !_auth.isPatient;
      final pid = _effectivePatientId;
      final futures = <Future<dynamic>>[
        _api.get(ApiEndpoints.membershipPlans),
        if (pid != null)
          _api.get('${ApiEndpoints.memberships}/patient/$pid')
        else
          _api.get(ApiEndpoints.membershipsAll),
        if (isClinic && _patients.isEmpty)
          _api.get(ApiEndpoints.getPatientList),
      ];
      final res = await Future.wait(futures);

      if (res[0].data is Map && res[0].data['data'] is List) {
        _plans = (res[0].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      if (res[1].data is Map && res[1].data['data'] is List) {
        _memberships = (res[1].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      if (res.length > 2 && res[2].data is Map && res[2].data['data'] is List) {
        _patients = (res[2].data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Memberships & Plans',
          'Unable to load membership plans or enrollments.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreatePlanSheet() async {
    final theme = Theme.of(context);
    final pureDark = _isPureDark(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          _CreatePlanSheet(api: _api, currencySymbol: _auth.currencySymbol),
    );
    if (saved == true && mounted) unawaited(_loadAll());
  }

  Future<void> _openEnrollSheet({int? preselectedPlanId}) async {
    if (_plans.isEmpty) {
      Get.snackbar('No Plans', 'Create a membership plan first.');
      return;
    }
    final theme = Theme.of(context);
    final pureDark = _isPureDark(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EnrollSheet(
        api: _api,
        currencySymbol: _auth.currencySymbol,
        plans: _plans,
        patients: _patients,
        fixedPatientId: _effectivePatientId,
        initialPlanId: preselectedPlanId,
      ),
    );
    if (saved == true && mounted) unawaited(_loadAll());
  }

  Future<void> _subscribeAndPayForPlan(Map<String, dynamic> plan) async {
    final planId = int.tryParse('${plan['id'] ?? ''}');
    final rawPid = _effectivePatientId;
    final patientId = rawPid is int ? rawPid : int.tryParse('${rawPid ?? ''}');
    if (planId == null || patientId == null || patientId <= 0) {
      Get.snackbar(
        'Unavailable',
        'Unable to resolve patient profile for membership checkout.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final price = double.tryParse('${plan['price'] ?? 0}') ?? 0;
    final planName = (plan['name'] ?? 'Membership Plan').toString();

    Future<void> completeEnrollment(String mode) async {
      try {
        final res = await _api.post(
          ApiEndpoints.membershipsAssign,
          data: {
            'plan_id': planId,
            'membership_plan_id': planId,
            'patient_id': patientId,
            'payment_mode': mode,
            'payment_status': 'paid',
          },
        );
        if (res.data is Map && res.data['status'] == true) {
          HapticUtils.medium();
          Get.snackbar(
            'Membership Activated',
            'You are now subscribed to $planName!',
            snackPosition: SnackPosition.BOTTOM,
          );
          if (mounted) unawaited(_loadAll());
        } else {
          Get.snackbar(
            'Activation Note',
            '${(res.data is Map ? res.data['message'] : null) ?? 'Payment recorded; please refresh or contact clinic support.'}',
            snackPosition: SnackPosition.BOTTOM,
          );
        }
      } catch (_) {
        Get.snackbar(
          'Activation Note',
          'Payment received; pull to refresh to sync membership.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    }

    if (price <= 0) {
      await completeEnrollment('free');
      return;
    }

    final patientName =
        (_auth.selectedMember?['name'] ??
                '${_auth.selectedMember?['first_name'] ?? ''} ${_auth.selectedMember?['surname'] ?? ''}')
            .toString()
            .trim();
    final resolvedName = patientName.isNotEmpty
        ? patientName
        : (_auth.currentUser?.name ?? 'Patient');
    final patientPhone =
        (_auth.selectedMember?['phone'] ?? _auth.currentUser?.phone ?? '')
            .toString();

    await RazorpayPaymentSheet.show(
      context,
      patientId: patientId,
      patientName: resolvedName,
      patientPhone: patientPhone.isNotEmpty ? patientPhone : null,
      hospitalId: _auth.activeHospitalId,
      initialAmount: price,
      initialDescription: 'Membership Plan: $planName',
      fixedAmount: true,
      onSuccess: () => unawaited(completeEnrollment('razorpay')),
    );
  }

  Future<void> _useBenefit(int membershipId, String service) async {
    try {
      final res = await _api.post(
        '${ApiEndpoints.memberships}/$membershipId/use-benefit',
        data: {'benefit_name': service},
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        unawaited(_loadAll());
      } else {
        Get.snackbar(
          'Quota Limit',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Quota reached'}',
        );
      }
    } catch (_) {
      Get.snackbar('Error', 'Unable to update benefit usage.');
    }
  }

  List<Map<String, dynamic>> _extractBenefitUsage(Map<String, dynamic> m) {
    final raw = m['benefit_usage'];
    if (raw is List) {
      return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    if (raw is Map) {
      return raw.entries.map((e) {
        final v = e.value is Map ? e.value as Map : const {};
        return <String, dynamic>{
          'name': e.key,
          'used': v['used'] ?? 0,
          'quota': v['quota'] ?? v['total'] ?? 1,
        };
      }).toList();
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final mutedSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.45 : 0.55,
          );

    final isClinic = !_auth.isPatient;
    final sym = _auth.currencySymbol;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: cardColor,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Memberships & Plans',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Care plans, member savings & active enrollments',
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
        // Preserved Refresh action for reuse (with theme_aware_app_bar import):
        // actions: [
        //   AppBarActionButton(
        //     tooltip: 'Refresh',
        //     icon: Icons.refresh_rounded,
        //     onPressed: () {
        //       HapticUtils.light();
        //       _loadAll();
        //     },
        //   ),
        //   const SizedBox(width: 12),
        // ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
      ),
      floatingActionButton: _canManagePlans
          ? FloatingActionButton.extended(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () {
                if (_plans.isEmpty) {
                  _openCreatePlanSheet();
                } else {
                  _openEnrollSheet();
                }
              },
              icon: const Icon(Icons.add_rounded),
              label: Text(
                _plans.isEmpty ? 'New Plan' : 'Enroll Patient',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (isClinic &&
                    widget.patientId == null &&
                    _patients.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                    child: DropdownButtonFormField<String?>(
                      initialValue: _selectedAdminPatientId?.toString(),
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Filter by Patient (Optional)',
                        isDense: true,
                        prefixIcon: Icon(Icons.person_search_rounded),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          child: Text('All Chain Members'),
                        ),
                        ..._patients.map((p) {
                          final name =
                              '${p['first_name'] ?? p['name'] ?? ''} ${p['surname'] ?? ''}'
                                  .trim();
                          return DropdownMenuItem<String?>(
                            value: '${p['id']}',
                            child: Text(name, overflow: TextOverflow.ellipsis),
                          );
                        }),
                      ],
                      onChanged: (v) {
                        setState(() => _selectedAdminPatientId = v);
                        _loadAll();
                      },
                    ),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    color: scheme.primary,
                    onRefresh: _loadAll,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
                      children: [
                        if (_canManagePlans) ...[
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: _openCreatePlanSheet,
                                  icon: const Icon(
                                    Icons.add_card_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('New Plan Tier'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: _openEnrollSheet,
                                  icon: const Icon(
                                    Icons.person_add_alt,
                                    size: 16,
                                  ),
                                  label: const Text('Enroll Patient'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (_plans.isNotEmpty) ...[
                          Row(
                            children: [
                              Expanded(
                                child: HospitalSectionHeader(
                                  title: 'Membership Plans (${_plans.length})',
                                  subtitle:
                                      'Swipe plans to compare member benefits',
                                ),
                              ),
                              Icon(
                                Icons.swipe_outlined,
                                size: 18,
                                color: scheme.primary,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _buildColorfulPlanCarousel(sym),
                          const SizedBox(height: 18),
                        ],
                        HospitalSectionHeader(
                          title: 'Active Enrollments (${_memberships.length})',
                          subtitle:
                              'Track included service quotas and renewals',
                        ),
                        const SizedBox(height: 10),
                        if (_memberships.isEmpty)
                          const HospitalEmptyState(
                            icon: Icons.card_membership_outlined,
                            title: 'No active membership enrollments yet',
                            subtitle: 'Explore the care plans above to unlock checkups and member savings.',
                          )
                        else
                          ..._memberships.map((m) {
                            final usages = _extractBenefitUsage(m);
                            final planName =
                                ((m['plan_snapshot'] is Map
                                            ? m['plan_snapshot']['name']
                                            : null) ??
                                        m['plan_name'] ??
                                        'Membership')
                                    .toString();
                            final status = (m['status'] ?? 'active').toString();
                            final member = (m['patient_name'] ?? '')
                                .toString()
                                .trim();
                            final endDate = (m['end_date'] ?? '-').toString();

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: cardColor,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: scheme.primary.withValues(
                                            alpha: pureDark ? 0.16 : 0.08,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: scheme.primary.withValues(
                                              alpha: 0.2,
                                            ),
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.card_membership_rounded,
                                          color: scheme.primary,
                                          size: 20,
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
                                                HospitalStatusBadge(
                                                  label: status,
                                                ),
                                                const SizedBox(width: 6),
                                                Flexible(
                                                  child: Text(
                                                    'Expires $endDate',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(
                                                          color: scheme
                                                              .onSurfaceVariant,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 5),
                                            Text(
                                              planName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 15,
                                                  ),
                                            ),
                                            if (member.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                'Member: $member',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (usages.isNotEmpty) ...[
                                    Divider(
                                      height: 22,
                                      color: borderColor.withValues(alpha: 0.7),
                                    ),
                                    ...usages.map((u) {
                                      final name = (u['name'] ?? 'Benefit')
                                          .toString();
                                      final used =
                                          int.tryParse('${u['used'] ?? 0}') ??
                                          0;
                                      final total =
                                          int.tryParse('${u['quota'] ?? 1}') ??
                                          1;
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 10,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          name,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: theme
                                                              .textTheme
                                                              .bodySmall
                                                              ?.copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                        ),
                                                      ),
                                                      Text(
                                                        '$used / $total used',
                                                        style: theme
                                                            .textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                              color: scheme
                                                                  .onSurfaceVariant,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 5),
                                                  ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                    child:
                                                        LinearProgressIndicator(
                                                          minHeight: 7,
                                                          backgroundColor:
                                                              mutedSurface,
                                                          value: total > 0
                                                              ? (used / total)
                                                                    .clamp(
                                                                      0.0,
                                                                      1.0,
                                                                    )
                                                              : 0,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (isClinic && used < total) ...[
                                              const SizedBox(width: 8),
                                              FilledButton.tonal(
                                                style: FilledButton.styleFrom(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                ),
                                                onPressed: () => _useBenefit(
                                                  int.parse('${m['id']}'),
                                                  name,
                                                ),
                                                child: const Text('Use 1'),
                                              ),
                                            ],
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildColorfulPlanCarousel(String sym) {
    const gradients = <List<Color>>[
      [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF06B6D4)],
      [Color(0xFF5B21B6), Color(0xFF7C3AED), Color(0xFFEC4899)],
      [Color(0xFF0F766E), Color(0xFF059669), Color(0xFF10B981)],
      [Color(0xFF9A3412), Color(0xFFEA580C), Color(0xFFF59E0B)],
      [Color(0xFF831843), Color(0xFFBE185D), Color(0xFFF43F5E)],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 274,
          child: PageView.builder(
            controller: _planPageController,
            itemCount: _plans.length,
            onPageChanged: (idx) => setState(() => _activePlanPage = idx),
            itemBuilder: (context, index) {
              final plan = _plans[index];
              final colors = gradients[index % gradients.length];
              final name = (plan['name'] ?? 'Dental Care Plan').toString();
              final type = (plan['plan_type'] ?? 'preventive')
                  .toString()
                  .toUpperCase();
              final price = '${plan['price'] ?? 0}';
              final discount = '${plan['discount_pct'] ?? 0}';
              final maxMembers = '${plan['max_members'] ?? 1}';
              final validityMonths = '${plan['validity_months'] ?? 12}';
              final rawServices = plan['included_services'];
              final serviceLabels = <String>[];
              if (rawServices is List) {
                for (final item in rawServices.take(3)) {
                  if (item is Map) {
                    final sName = (item['name'] ?? item['title'] ?? '')
                        .toString()
                        .trim();
                    final quota = item['quota'] ?? item['qty'] ?? 1;
                    if (sName.isNotEmpty) {
                      serviceLabels.add('$sName (${quota}x)');
                    }
                  } else if (item != null &&
                      item.toString().trim().isNotEmpty) {
                    serviceLabels.add(item.toString().trim());
                  }
                }
              }

              final planId = int.tryParse('${plan['id'] ?? ''}');
              final isPatient = _auth.isPatient;

              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: colors,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: colors.first.withValues(alpha: 0.28),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -24,
                        top: -24,
                        child: Container(
                          width: 110,
                          height: 110,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                      ),
                      Positioned(
                        left: -18,
                        bottom: -30,
                        child: Container(
                          width: 90,
                          height: 90,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    type,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '$discount% OFF',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '$sym$price',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      '$validityMonths mo • $maxMembers mbrs',
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.85,
                                        ),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (serviceLabels.isNotEmpty)
                              Wrap(
                                spacing: 6,
                                runSpacing: 5,
                                children: serviceLabels
                                    .map(
                                      (label) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.18,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              )
                            else
                              Text(
                                'Includes preventive dental care & member savings up to $discount%.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 12,
                                ),
                              ),
                            const Spacer(),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: colors.first,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () {
                                  if (isPatient) {
                                    _subscribeAndPayForPlan(plan);
                                  } else {
                                    _openEnrollSheet(preselectedPlanId: planId);
                                  }
                                },
                                icon: Icon(
                                  isPatient
                                      ? Icons.payments_rounded
                                      : Icons.person_add_alt_1_rounded,
                                  size: 17,
                                ),
                                label: Text(
                                  isPatient
                                      ? 'Subscribe & Pay $sym$price'
                                      : 'Enroll Patient • $sym$price',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (_plans.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_plans.length, (i) {
              final active = i == _activePlanPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outlineVariant
                            .withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

class _CreatePlanSheet extends StatefulWidget {
  const _CreatePlanSheet({required this.api, required this.currencySymbol});
  final ApiServices api;
  final String currencySymbol;

  @override
  State<_CreatePlanSheet> createState() => _CreatePlanSheetState();
}

class _CreatePlanSheetState extends State<_CreatePlanSheet> {
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController(text: '2499');
  final _discountCtrl = TextEditingController(text: '15');
  final _maxMemCtrl = TextEditingController(text: '4');
  final _servicesCtrl = TextEditingController(
    text: 'Annual Checkup:2, Scaling & Polishing:1, IOPA X-Ray:2',
  );
  var _planType = 'family';
  var _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _discountCtrl.dispose();
    _maxMemCtrl.dispose();
    _servicesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        6,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.add_card_rounded,
                    color: scheme.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'New Preventive / Family / Corporate Plan',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Plan Name *'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _planType,
              decoration: const InputDecoration(labelText: 'Tier Type'),
              items: const [
                DropdownMenuItem(
                  value: 'preventive',
                  child: Text('Preventive Care'),
                ),
                DropdownMenuItem(
                  value: 'family',
                  child: Text('Family Multi-Member'),
                ),
                DropdownMenuItem(
                  value: 'corporate',
                  child: Text('Corporate Wellness'),
                ),
              ],
              onChanged: (v) => setState(() => _planType = v ?? 'family'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Price (${widget.currencySymbol})',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _discountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Discount %'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _maxMemCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Max Members'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _servicesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Included Quota (Service:Qty, ...)',
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving
                  ? null
                  : () async {
                      if (_nameCtrl.text.trim().isEmpty) return;
                      setState(() => _saving = true);
                      try {
                        final items = _servicesCtrl.text
                            .split(',')
                            .map((s) => s.trim())
                            .where((s) => s.contains(':'))
                            .map((s) {
                              final parts = s.split(':');
                              return {
                                'name': parts[0].trim(),
                                'quota': int.tryParse(parts[1].trim()) ?? 1,
                              };
                            })
                            .toList();
                        final res = await widget.api.post(
                          ApiEndpoints.membershipPlans,
                          data: {
                            'name': _nameCtrl.text.trim(),
                            'plan_type': _planType,
                            'price': double.tryParse(_priceCtrl.text) ?? 0,
                            'discount_pct':
                                double.tryParse(_discountCtrl.text) ?? 0,
                            'max_members': int.tryParse(_maxMemCtrl.text) ?? 1,
                            'validity_months': 12,
                            'included_services': items,
                          },
                        );
                        if (res.data is Map && res.data['status'] == true) {
                          if (context.mounted) Navigator.pop(context, true);
                          HapticUtils.medium();
                        } else {
                          Get.snackbar(
                            'Error',
                            '${(res.data is Map ? res.data['message'] : null) ?? 'Could not create plan'}',
                          );
                        }
                      } catch (_) {
                        Get.snackbar('Error', 'Unable to save plan.');
                      } finally {
                        if (mounted) setState(() => _saving = false);
                      }
                    },
              child: Text(_saving ? 'Creating...' : 'Create Plan'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnrollSheet extends StatefulWidget {
  const _EnrollSheet({
    required this.api,
    required this.currencySymbol,
    required this.plans,
    required this.patients,
    this.fixedPatientId,
    this.initialPlanId,
  });

  final ApiServices api;
  final String currencySymbol;
  final List<Map<String, dynamic>> plans;
  final List<Map<String, dynamic>> patients;
  final dynamic fixedPatientId;
  final int? initialPlanId;

  @override
  State<_EnrollSheet> createState() => _EnrollSheetState();
}

class _EnrollSheetState extends State<_EnrollSheet> {
  final _corpCtrl = TextEditingController();
  String _paymentMode = 'cash';
  int? _selectedPlanId;
  dynamic _selectedPatient;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedPlanId =
        widget.initialPlanId ?? int.tryParse('${widget.plans.first['id']}');
    _selectedPatient =
        widget.fixedPatientId ??
        (widget.patients.isNotEmpty ? widget.patients.first['id'] : null);
  }

  @override
  void dispose() {
    _corpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        6,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.card_membership_rounded,
                  color: scheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Enroll in Membership Plan',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (widget.fixedPatientId == null && widget.patients.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DropdownButtonFormField<String>(
                initialValue: _selectedPatient?.toString(),
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Patient *'),
                items: widget.patients.map((p) {
                  final name =
                      '${p['first_name'] ?? p['name'] ?? ''} ${p['surname'] ?? ''}'
                          .trim();
                  return DropdownMenuItem<String>(
                    value: '${p['id']}',
                    child: Text(name, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _selectedPatient = v),
              ),
            ),
          DropdownButtonFormField<int>(
            initialValue: _selectedPlanId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Plan *'),
            items: widget.plans
                .map(
                  (p) => DropdownMenuItem<int>(
                    value: int.tryParse('${p['id']}'),
                    child: Text(
                      '${p['name']} (${widget.currencySymbol}${p['price']})',
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _selectedPlanId = v),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _paymentMode,
            decoration: const InputDecoration(labelText: 'Payment Mode'),
            items: const [
              DropdownMenuItem(value: 'cash', child: Text('Cash')),
              DropdownMenuItem(value: 'upi', child: Text('UPI')),
              DropdownMenuItem(value: 'card', child: Text('Card')),
              DropdownMenuItem(
                value: 'bank_transfer',
                child: Text('Bank Transfer'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _paymentMode = v);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _corpCtrl,
            decoration: const InputDecoration(
              labelText: 'Corporate Code (Optional)',
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving
                ? null
                : () async {
                    if (_selectedPlanId == null || _selectedPatient == null) {
                      Get.snackbar('Validation', 'Select a patient and plan.');
                      return;
                    }
                    setState(() => _saving = true);
                    try {
                      final res = await widget.api.post(
                        ApiEndpoints.membershipsAssign,
                        data: {
                          'plan_id': _selectedPlanId,
                          'membership_plan_id': _selectedPlanId,
                          'patient_id': _selectedPatient,
                          'payment_mode': _paymentMode,
                          'payment_status': 'paid',
                          if (_corpCtrl.text.trim().isNotEmpty)
                            'corporate_code': _corpCtrl.text.trim(),
                        },
                      );
                      if (res.data is Map && res.data['status'] == true) {
                        if (context.mounted) Navigator.pop(context, true);
                        HapticUtils.medium();
                      } else {
                        Get.snackbar(
                          'Error',
                          '${(res.data is Map ? res.data['message'] : null) ?? 'Could not enroll patient'}',
                        );
                      }
                    } catch (_) {
                      Get.snackbar('Error', 'Unable to enroll.');
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
            child: Text(_saving ? 'Enrolling...' : 'Confirm Enrollment'),
          ),
        ],
      ),
    );
  }
}
