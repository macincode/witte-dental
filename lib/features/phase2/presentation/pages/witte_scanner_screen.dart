import 'dart:async' show unawaited;

import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';
import '../widgets/witte_copilot_scanner_widgets.dart';

class WitteScannerScreen extends StatefulWidget {
  const WitteScannerScreen({super.key});

  @override
  State<WitteScannerScreen> createState() => _WitteScannerScreenState();
}

class _WitteScannerScreenState extends State<WitteScannerScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final TextEditingController _queryCtrl = TextEditingController();

  static const List<Map<String, String>> _scopes = [
    {'id': 'all', 'label': 'All Scopes'},
    {'id': 'revenue', 'label': 'Revenue & Dues'},
    {'id': 'crm', 'label': 'CRM & Waitlist'},
    {'id': 'clinical', 'label': 'Clinical & Labs'},
    {'id': 'inventory', 'label': 'FEFO & Biomed'},
    {'id': 'compliance', 'label': 'Compliance QA'},
  ];

  bool _loading = true;
  bool _acting = false;
  String _scope = 'all';
  String _priority = 'all';
  String _sortBy = 'score';
  int _days = 30;
  int _minScore = 0;
  int _minAmount = 0;
  bool _actionableOnly = false;
  String _currency = '₹';
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _items = [];
  final Set<String> _selectedIds = {};
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map) {
      if (args['q'] != null) _queryCtrl.text = args['q'].toString();
      if (args['scope'] != null) _scope = args['scope'].toString();
      if (args['days'] is int) _days = args['days'] as int;
      if (args['min_score'] is int) _minScore = args['min_score'] as int;
      if (args['min_amount'] is int) _minAmount = args['min_amount'] as int;
    }
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_runScan());
    });
    _runScan();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    _queryCtrl.dispose();
    super.dispose();
  }

  bool _isPureDark(BuildContext context) {
    return (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
  }

  bool get _hasActiveFilters =>
      _scope != 'all' ||
      _priority != 'all' ||
      _minScore > 0 ||
      _minAmount > 0 ||
      _days != 30 ||
      _sortBy != 'score' ||
      _actionableOnly ||
      _queryCtrl.text.trim().isNotEmpty;

  void _resetFilters() {
    HapticUtils.selection();
    setState(() {
      _scope = 'all';
      _priority = 'all';
      _sortBy = 'score';
      _days = 30;
      _minScore = 0;
      _minAmount = 0;
      _actionableOnly = false;
      _queryCtrl.clear();
    });
    unawaited(_runScan());
  }

  Future<void> _runScan() async {
    setState(() => _loading = true);
    String? errorMsg;
    var succeeded = false;

    final queryParams = <String, dynamic>{
      'q': _queryCtrl.text.trim(),
      'scope': _scope,
      'priority': _priority,
      'days': _days,
      'min_score': _minScore,
      'min_amount': _minAmount,
      'sort_by': _sortBy,
      'actionable_only': _actionableOnly.toString(),
    };
    final scanOptions = Options(
      validateStatus: (s) => s != null && s <= 499,
      receiveTimeout: const Duration(seconds: 60),
      extra: const {'suppressErrorPage': true, 'retryOnConnectionReset': true},
    );

    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          final res = await _api.get(
            ApiEndpoints.scannerScan,
            queryParameters: queryParams,
            options: scanOptions,
          );
          if ((res.statusCode ?? 500) < 300 &&
              res.data is Map &&
              res.data['status'] == true) {
            final d = res.data as Map;
            if (d['meta'] is Map) {
              _currency = ((d['meta'] as Map)['currency_symbol'] ?? '₹')
                  .toString();
            }
            if (d['summary'] is Map) {
              _summary = Map<String, dynamic>.from(d['summary'] as Map);
            }
            _items = ((d['items'] as List?) ?? const [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList();
            _selectedIds.clear();
            succeeded = true;
            break;
          }
          errorMsg = ApiServices.extractErrorMessage(
            res.data,
            fallback: 'Could not complete branch scan.',
          );
        } catch (e) {
          errorMsg = e.toString().replaceFirst('Exception: ', '');
        }
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 350));
        }
      }
      if (!succeeded && mounted) {
        Get.snackbar(
          'Witte Scanner',
          errorMsg?.isNotEmpty == true
              ? errorMsg!
              : 'Could not complete branch scan.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _executeActions(List<Map<String, dynamic>> targets) async {
    if (targets.isEmpty || _acting) return;
    HapticUtils.medium();
    setState(() => _acting = true);
    try {
      final res = await _api.post(
        ApiEndpoints.scannerAct,
        data: {'items': targets},
        options: Options(
          validateStatus: (s) => s != null && s <= 499,
          extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
        ),
      );
      final msg =
          (res.data is Map ? res.data['message'] : null)?.toString() ??
          'Action executed.';
      Get.snackbar('Witte Scanner', msg, snackPosition: SnackPosition.BOTTOM);
      await _runScan();
    } catch (_) {
      Get.snackbar(
        'Witte Scanner',
        'Failed to execute scanner action.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Color _priorityColor(String priority, ColorScheme scheme) {
    switch (priority.toLowerCase()) {
      case 'critical':
        return scheme.error;
      case 'high':
        return AppTheme.warningColor;
      default:
        return scheme.primary;
    }
  }

  IconData _scopeIcon(String scope) {
    switch (scope.toLowerCase()) {
      case 'revenue':
        return Icons.payments_outlined;
      case 'crm':
        return Icons.groups_outlined;
      case 'clinical':
        return Icons.medical_services_outlined;
      case 'inventory':
        return Icons.inventory_2_outlined;
      case 'compliance':
        return Icons.verified_user_outlined;
      default:
        return Icons.radar_rounded;
    }
  }

  void _openFindingDetail(BuildContext context, Map<String, dynamic> item) {
    final priority = (item['priority'] ?? 'medium').toString();
    final score = item['score'] ?? 0;
    final scope = (item['scope'] ?? 'general').toString().toUpperCase();
    final title = (item['title'] ?? 'Risk Signal').toString();
    final subtitle = (item['subtitle'] ?? '').toString();
    final est = ((item['estimated_value'] ?? 0) as num).toDouble();
    final canAct =
        item['action_type'] != null && item['action_type'] != 'open_module';
    final actionLabel = (item['action_label'] ?? 'Execute').toString();

    HospitalDetailSheet.show(
      context,
      title: title,
      subtitle: '$scope • Score $score',
      badge: priority.toUpperCase(),
      icon: _scopeIcon(scope),
      fields: [
        HospitalDetailField(
          label: 'Scope Category',
          value: scope,
          icon: _scopeIcon(scope),
        ),
        HospitalDetailField(
          label: 'Risk Score',
          value: '$score / 100 (${priority.toUpperCase()})',
          icon: Icons.speed_rounded,
        ),
        if (est > 0)
          HospitalDetailField(
            label: 'Estimated Impact',
            value: '$_currency${est.toStringAsFixed(0)}',
            icon: Icons.currency_rupee_rounded,
          ),
        if (subtitle.isNotEmpty)
          HospitalDetailField(
            label: 'Signal Details',
            value: subtitle,
            icon: Icons.info_outline_rounded,
          ),
      ],
      actions: canAct
          ? [
              FilledButton.icon(
                onPressed: _acting
                    ? null
                    : () {
                        Navigator.pop(context);
                        unawaited(_executeActions([item]));
                      },
                icon: const Icon(Icons.bolt_rounded, size: 17),
                label: Text(actionLabel),
              ),
            ]
          : const [],
    );
  }

  @override
  Widget build(BuildContext context) {
    final actionable = _items
        .where(
          (i) => i['action_type'] != null && i['action_type'] != 'open_module',
        )
        .toList();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final containerHigh = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.45 : 0.55);
    final tealColor = isDark ? AppTheme.tealAccent : Colors.teal.shade700;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Witte Scanner',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Clinic Alerts & Priority Triage',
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
            tooltip: 'Re-Scan',
            icon: Icons.refresh_rounded,
            onPressed: () {
              if (_loading) return;
              HapticUtils.light();
              unawaited(_runScan());
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      floatingActionButton: const Padding(
        padding: EdgeInsets.only(bottom: 112),
        child: FloatingCopilotFab(circular: true, label: 'Ask AI'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                _KpiTile(
                  label: 'Signals',
                  value: '${_summary['total_findings'] ?? 0}',
                  color: scheme.primary,
                  cardColor: cardColor,
                  borderColor: borderColor,
                ),
                const SizedBox(width: 8),
                _KpiTile(
                  label: 'Critical',
                  value: '${_summary['critical_count'] ?? 0}',
                  color: scheme.error,
                  cardColor: cardColor,
                  borderColor: borderColor,
                ),
                const SizedBox(width: 8),
                _KpiTile(
                  label: 'At-Risk Value',
                  value:
                      '$_currency${((_summary['value_at_risk'] ?? 0) as num).toStringAsFixed(0)}',
                  color: tealColor,
                  cardColor: cardColor,
                  borderColor: borderColor,
                ),
              ],
            ),
          ),
          if (_selectedIds.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: tealColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: tealColor.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_selectedIds.length} actionable finding(s) selected',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: tealColor,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _acting
                        ? null
                        : () => setState(_selectedIds.clear),
                    child: const Text('Clear'),
                  ),
                  const SizedBox(width: 4),
                  FilledButton(
                    onPressed: _acting
                        ? null
                        : () => unawaited(
                            _executeActions(
                              actionable
                                  .where(
                                    (i) => _selectedIds.contains(
                                      i['scan_id']?.toString(),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                    child: Text(_acting ? 'Running...' : 'Execute All'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: scheme.primary,
                    onRefresh: _runScan,
                    child: _items.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(16, 28, 16, 32),
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 30,
                                ),
                                decoration: BoxDecoration(
                                  color: cardColor,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Column(
                                  children: [
                                    HospitalEmptyState(
                                      icon: Icons.verified_outlined,
                                      title: 'Clean scan — no active risks',
                                      subtitle:
                                          'No signals matched ($_scope, ${_days}d window).',
                                    ),
                                    if (_hasActiveFilters) ...[
                                      const SizedBox(height: 12),
                                      OutlinedButton.icon(
                                        onPressed: _resetFilters,
                                        icon: const Icon(
                                          Icons.filter_alt_off_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('Reset Filters'),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            itemCount: _items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final item = _items[idx];
                              final scanId = (item['scan_id'] ?? '').toString();
                              final priority = (item['priority'] ?? 'medium')
                                  .toString();
                              final scope = (item['scope'] ?? '').toString();
                              final score = item['score'] ?? 0;
                              final canAct =
                                  item['action_type'] != null &&
                                  item['action_type'] != 'open_module';
                              final pColor = _priorityColor(priority, scheme);
                              final est = ((item['estimated_value'] ?? 0) as num)
                                  .toDouble();

                              return Material(
                                color: cardColor,
                                borderRadius: BorderRadius.circular(18),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () {
                                    HapticUtils.selection();
                                    _openFindingDetail(context, item);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: priority == 'critical'
                                            ? scheme.error.withValues(
                                                alpha: 0.45,
                                              )
                                            : borderColor,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            if (canAct) ...[
                                              SizedBox(
                                                width: 24,
                                                height: 24,
                                                child: Checkbox(
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  value: _selectedIds.contains(
                                                    scanId,
                                                  ),
                                                  onChanged: (v) {
                                                    setState(() {
                                                      if (v == true) {
                                                        _selectedIds.add(
                                                          scanId,
                                                        );
                                                      } else {
                                                        _selectedIds.remove(
                                                          scanId,
                                                        );
                                                      }
                                                    });
                                                  },
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: pColor.withValues(
                                                  alpha: pureDark ? 0.22 : 0.12,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Icon(
                                                _scopeIcon(scope),
                                                size: 18,
                                                color: pColor,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 3,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: pColor.withValues(
                                                        alpha: 0.14,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            7,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      'Score $score · ${priority.toUpperCase()}',
                                                      style: TextStyle(
                                                        color: pColor,
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  Text(
                                                    scope.toUpperCase(),
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (est > 0) ...[
                                              const SizedBox(width: 6),
                                              Text(
                                                '$_currency${est.toStringAsFixed(0)}',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w800,
                                                  color: tealColor,
                                                ),
                                              ),
                                            ],
                                            const SizedBox(width: 6),
                                            Container(
                                              width: 26,
                                              height: 26,
                                              decoration: BoxDecoration(
                                                color: containerHigh,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Icon(
                                                Icons.chevron_right_rounded,
                                                size: 17,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 9),
                                        Text(
                                          (item['title'] ?? '').toString(),
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          (item['subtitle'] ?? '').toString(),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                        if (canAct) ...[
                                          const SizedBox(height: 10),
                                          Align(
                                            alignment: Alignment.centerRight,
                                            child: FilledButton.tonalIcon(
                                              style: FilledButton.styleFrom(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                              ),
                                              onPressed: _acting
                                                  ? null
                                                  : () => unawaited(
                                                      _executeActions([item]),
                                                    ),
                                              icon: const Icon(
                                                Icons.bolt_rounded,
                                                size: 15,
                                              ),
                                              label: Text(
                                                (item['action_label'] ??
                                                        'Execute')
                                                    .toString(),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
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

          // Full-Length Bottom Scanner Search & Multi-Parameter Bar
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: cardColor,
                border: Border(top: BorderSide(color: borderColor)),
                boxShadow: pureDark
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 10,
                          offset: const Offset(0, -3),
                        ),
                      ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _ScannerParamChip<String>(
                          value: _scope,
                          active: _scope != 'all',
                          containerColor: containerHigh,
                          borderColor: borderColor,
                          items: _scopes
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s['id'],
                                  child: Text(
                                    s['label']!,
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _scope = v);
                              unawaited(_runScan());
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        _ScannerParamChip<String>(
                          value: _priority,
                          active: _priority != 'all',
                          containerColor: containerHigh,
                          borderColor: borderColor,
                          items: const [
                            DropdownMenuItem(
                              value: 'all',
                              child: Text(
                                'Priority: All',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'critical',
                              child: Text(
                                'Critical',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'high',
                              child: Text(
                                'High',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'medium',
                              child: Text(
                                'Medium',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _priority = v);
                              unawaited(_runScan());
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        _ScannerParamChip<int>(
                          value: _minScore,
                          active: _minScore > 0,
                          containerColor: containerHigh,
                          borderColor: borderColor,
                          items: const [
                            DropdownMenuItem(
                              value: 0,
                              child: Text(
                                'Score ≥ 0',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 65,
                              child: Text(
                                'Score ≥ 65',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 70,
                              child: Text(
                                'Score ≥ 70',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 85,
                              child: Text(
                                'Score ≥ 85',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _minScore = v);
                              unawaited(_runScan());
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        _ScannerParamChip<int>(
                          value: _minAmount,
                          active: _minAmount > 0,
                          containerColor: containerHigh,
                          borderColor: borderColor,
                          items: [
                            DropdownMenuItem(
                              value: 0,
                              child: Text(
                                'Any $_currency',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 1000,
                              child: Text(
                                '≥ ${_currency}1k',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 5000,
                              child: Text(
                                '≥ ${_currency}5k',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 10000,
                              child: Text(
                                '≥ ${_currency}10k',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _minAmount = v);
                              unawaited(_runScan());
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        _ScannerParamChip<int>(
                          value: _days,
                          active: _days != 30,
                          containerColor: containerHigh,
                          borderColor: borderColor,
                          items: const [
                            DropdownMenuItem(
                              value: 7,
                              child: Text(
                                '7d',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 30,
                              child: Text(
                                '30d',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 90,
                              child: Text(
                                '90d',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 365,
                              child: Text(
                                '1y',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _days = v);
                              unawaited(_runScan());
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        _ScannerParamChip<String>(
                          value: _sortBy,
                          active: _sortBy != 'score',
                          containerColor: containerHigh,
                          borderColor: borderColor,
                          items: const [
                            DropdownMenuItem(
                              value: 'score',
                              child: Text(
                                'Sort: Score',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'value',
                              child: Text(
                                'Sort: Value',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'recent',
                              child: Text(
                                'Sort: Recent',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _sortBy = v);
                              unawaited(_runScan());
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          visualDensity: VisualDensity.compact,
                          showCheckmark: false,
                          backgroundColor: containerHigh,
                          selectedColor: scheme.primary.withValues(alpha: 0.16),
                          side: BorderSide(
                            color: _actionableOnly
                                ? scheme.primary
                                : borderColor,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          label: Text(
                            '1-Click Only',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _actionableOnly
                                  ? scheme.primary
                                  : scheme.onSurface,
                            ),
                          ),
                          selected: _actionableOnly,
                          onSelected: (v) {
                            setState(() => _actionableOnly = v);
                            unawaited(_runScan());
                          },
                        ),
                        if (_hasActiveFilters) ...[
                          const SizedBox(width: 6),
                          ActionChip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: containerHigh,
                            side: BorderSide(color: borderColor),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            avatar: const Icon(
                              Icons.filter_alt_off_rounded,
                              size: 14,
                            ),
                            label: const Text(
                              'Reset',
                              style: TextStyle(fontSize: 11),
                            ),
                            onPressed: _resetFilters,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _queryCtrl,
                          textInputAction: TextInputAction.search,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => unawaited(_runScan()),
                          style: const TextStyle(fontSize: 12.5),
                          decoration: InputDecoration(
                            hintText:
                                'Scan query ("unpaid >5000", "critical", "UHID-...")',
                            isDense: true,
                            filled: true,
                            fillColor: containerHigh,
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 18,
                            ),
                            suffixIcon: _queryCtrl.text.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear Query',
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                    ),
                                    onPressed: () {
                                      setState(_queryCtrl.clear);
                                      unawaited(_runScan());
                                    },
                                  )
                                : null,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: borderColor),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _loading ? null : () => unawaited(_runScan()),
                        icon: const Icon(Icons.radar_rounded, size: 16),
                        label: const Text(
                          'Scan',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerParamChip<T> extends StatelessWidget {
  const _ScannerParamChip({
    required this.value,
    required this.active,
    required this.containerColor,
    required this.borderColor,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final bool active;
  final Color containerColor;
  final Color borderColor;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final matchingCount = items.where((i) => i.value == value).length;
    final safeValue = matchingCount == 1
        ? value
        : (items.isNotEmpty ? items.first.value : null);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: active ? scheme.primary.withValues(alpha: 0.14) : containerColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: active ? scheme.primary : borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isDense: true,
          value: safeValue,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? scheme.primary : scheme.onSurface,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
    required this.cardColor,
    required this.borderColor,
  });
  final String label;
  final String value;
  final Color color;
  final Color cardColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
