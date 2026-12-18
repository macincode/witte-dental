import 'package:dio/dio.dart' show Options;
// import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';
import '../shared/widgets/theme_aware_app_bar.dart';

class DoctorEarningsScreen extends StatefulWidget {
  const DoctorEarningsScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<DoctorEarningsScreen> createState() => _DoctorEarningsScreenState();
}

class _DoctorEarningsScreenState extends State<DoctorEarningsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  num _totalEarning = 0;
  List<Map<String, dynamic>> _entries = [];
  String? _message;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadEarnings();
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  Future<void> _loadEarnings() async {
    setState(() {
      _isLoading = true;
      _message = null;
    });
    try {
      final user = _auth.currentUser;
      final response = await _api.post(
        ApiEndpoints.doctorEarning,
        data: {'id': user?.id},
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final data = body['data'] as Map;
        final totalRaw = data['total_earning'] ?? 0;
        final listRaw = data['doctor_earning'] ?? [];
        if (mounted) {
          setState(() {
            _totalEarning = num.tryParse(totalRaw.toString()) ?? 0;
            _entries = listRaw is List
                ? listRaw
                      .whereType<Map>()
                      .map(Map<String, dynamic>.from)
                      .toList()
                : [];
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _entries = [];
            _totalEarning = 0;
            _message = body is Map && body['message'] != null
                ? body['message'].toString()
                : 'No earning records found.';
          });
        }
      }
    } catch (e) {
      debugPrint('Failed to fetch doctor earnings: $e');
      if (mounted) {
        setState(
          () => _message =
              'Earnings couldn’t be loaded. Pull down or tap to try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _filteredEntries {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _entries;
    return _entries.where((item) {
      final treatment =
          (item['treatment_method'] ??
                  item['treatment_procedure'] ??
                  item['treatment_name'] ??
                  '')
              .toString()
              .toLowerCase();
      final patient = (item['patient_name'] ?? '').toString().toLowerCase();
      final date = (item['appointment_date'] ?? '').toString().toLowerCase();
      return treatment.contains(q) || patient.contains(q) || date.contains(q);
    }).toList();
  }

  ({String day, String month}) _dateBadgeParts(String rawDate) {
    final parsed = DateTime.tryParse(rawDate.trim());
    if (parsed != null) {
      return (
        day: DateFormat('dd').format(parsed),
        month: DateFormat('MMM').format(parsed).toUpperCase(),
      );
    }
    return (day: '₹', month: 'PAY');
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
    final activeBranch = (_auth.currentHospital?['name'] ?? '')
        .toString()
        .trim();

    final filtered = _filteredEntries;
    final avgShare = _entries.isNotEmpty
        ? (_totalEarning / _entries.length).round()
        : 0;

    return Scaffold(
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
              'My Earnings',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              activeBranch.isNotEmpty ? activeBranch : 'Revenue & Payslips',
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
            tooltip: 'View Payslip PDF',
            icon: Icons.receipt_long_rounded,
            onPressed: () {
              HapticUtils.light();
              Get.toNamed(AppConstants.payslipRoute);
            },
          ),
          if (widget.embedded) ...[
            const SizedBox(width: 8),
            const AppBarNotificationButton(),
          ],
          // Preserved Refresh action for reuse:
          // IconButton(icon: const Icon(Icons.refresh), onPressed: _loadEarnings),
          const SizedBox(width: 12),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              color: scheme.primary,
              onRefresh: _loadEarnings,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: pureDark
                            ? const [Color(0xFF0F213E), Color(0xFF091426)]
                            : isDark
                            ? const [Color(0xFF162B4D), Color(0xFF0F1F38)]
                            : const [Color(0xFF145BD9), Color(0xFF0EA5E9)],
                      ),
                      border: Border.all(
                        color: pureDark
                            ? AppTheme.pureDarkBorderColor
                            : Colors.white.withValues(
                                alpha: isDark ? 0.14 : 0.16,
                              ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'TOTAL DOCTOR EARNINGS',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.65,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '₹$_totalEarning',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: () {
                              HapticUtils.light();
                              Get.toNamed(AppConstants.payslipRoute);
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF0F172A),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              Icons.picture_as_pdf_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'View & Download Payslip',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _EarningsStatTile(
                          label: 'Cases Settled',
                          value: '${_entries.length}',
                          icon: Icons.medical_services_outlined,
                          accent: scheme.primary,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          isDark: isDark,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _EarningsStatTile(
                          label: 'Avg Share',
                          value: '₹$avgShare',
                          icon: Icons.trending_up_rounded,
                          accent: AppTheme.successColor,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          isDark: isDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  HospitalSearchField(
                    hintText: 'Search procedure, patient, or date...',
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                  const SizedBox(height: 14),
                  if (filtered.isEmpty)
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
                      child: Column(
                        children: [
                          HospitalEmptyState(
                            icon: Icons.payments_outlined,
                            title: _entries.isEmpty
                                ? (_message ?? 'No earning entries yet.')
                                : 'No matching earning records found.',
                          ),
                          if (_message != null) ...[
                            const SizedBox(height: 10),
                            FilledButton.tonalIcon(
                              onPressed: _loadEarnings,
                              icon: const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('Try again'),
                            ),
                          ],
                        ],
                      ),
                    )
                  else ...[
                    HospitalSectionHeader(
                      title: 'Payout Ledger',
                      subtitle:
                          '${filtered.length} ${filtered.length == 1 ? 'record' : 'records'} • Tap for fee split details',
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < filtered.length; i++) ...[
                      _buildEarningCard(
                        context,
                        item: filtered[i],
                        cardColor: cardColor,
                        borderColor: borderColor,
                        isDark: isDark,
                      ),
                      if (i < filtered.length - 1) const SizedBox(height: 10),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildEarningCard(
    BuildContext context, {
    required Map<String, dynamic> item,
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final treatment =
        (item['treatment_method'] ??
                item['treatment_procedure'] ??
                item['treatment_name'] ??
                'Treatment')
            .toString();
    final patient = (item['patient_name'] ?? 'Patient').toString();
    final date = (item['appointment_date'] ?? '').toString();
    final doctorPrice = (item['doctor_price'] ?? 0).toString();
    final badge = _dateBadgeParts(date);

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => HospitalDetailSheet.show(
          context,
          title: treatment,
          subtitle: 'Patient: $patient',
          badge: '₹$doctorPrice',
          icon: Icons.monetization_on_rounded,
          fields: [
            HospitalDetailField(
              label: 'Procedure / Method',
              value:
                  '${item['treatment_procedure'] ?? ''} • ${item['treatment_method'] ?? ''}',
              icon: Icons.medical_services_outlined,
            ),
            HospitalDetailField(
              label: 'Method Price / Doctor Share',
              value:
                  'Method: ₹${item['method_price'] ?? 0} • Share: ₹$doctorPrice',
              icon: Icons.payments_outlined,
            ),
            HospitalDetailField(
              label: 'Appointment Date & Time',
              value: '$date ${item['appointment_time'] ?? ''}',
              icon: Icons.schedule_rounded,
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 54,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: isDark ? 0.16 : 0.08),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.24),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      badge.day,
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      badge.month,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      treatment,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      date.isNotEmpty ? '$patient • $date' : patient,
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
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.successColor.withValues(
                    alpha: isDark ? 0.18 : 0.1,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.successColor.withValues(alpha: 0.28),
                  ),
                ),
                child: Text(
                  '₹$doctorPrice',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: isDark
                        ? Color.lerp(AppTheme.successColor, Colors.white, 0.3)
                        : AppTheme.successColor,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EarningsStatTile extends StatelessWidget {
  const _EarningsStatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.cardColor,
    required this.borderColor,
    required this.isDark,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final Color cardColor;
  final Color borderColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: accent, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
