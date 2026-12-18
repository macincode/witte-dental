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
    switch (priority) {
      case 'critical':
        return scheme.error;
      case 'high':
        return Colors.amber.shade800;
      default:
        return scheme.primary;
    }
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
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final tealColor = isDark ? AppTheme.tealAccent : Colors.teal.shade700;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Witte Scanner',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            Text(
              'Clinic Alerts & Priority Triage',
              style: TextStyle(fontSize: 10.5),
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
        padding: EdgeInsets.only(bottom: 104),
        child: FloatingCopilotFab(
          circular: true,
          label: 'Ask AI',
        ),
      ),
      body: Column(
        children: [
          // KPI Summary Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Row(
              children: [
                _KpiTile(
                  label: 'Signals',
                  value: '${_summary['total_findings'] ?? 0}',
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                _KpiTile(
                  label: 'Critical',
                  value: '${_summary['critical_count'] ?? 0}',
                  color: scheme.error,
                ),
                const SizedBox(width: 8),
                _KpiTile(
                  label: 'At-Risk Value',
                  value:
                      '$_currency${((_summary['value_at_risk'] ?? 0) as num).toStringAsFixed(0)}',
                  color: tealColor,
                ),
              ],
            ),
          ),

          if (_selectedIds.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(14, 2, 14, 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: tealColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tealColor.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_selectedIds.length} actionable finding(s) selected',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: tealColor,
                      ),
                    ),
                  ),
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
                : _items.isEmpty
                ? Center(
                    child: Text(
                      'Clean scan! No risks matched ($_scope, ${_days}d).',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _runScan,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
                      itemCount: _items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final item = _items[idx];
                        final scanId = (item['scan_id'] ?? '').toString();
                        final priority = (item['priority'] ?? 'medium')
                            .toString();
                        final score = item['score'] ?? 0;
                        final canAct =
                            item['action_type'] != null &&
                            item['action_type'] != 'open_module';
                        final pColor = _priorityColor(priority, scheme);
                        final est = ((item['estimated_value'] ?? 0) as num)
                            .toDouble();

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Row(
                                  children: [
                                    if (canAct)
                                      Checkbox(
                                        visualDensity: VisualDensity.compact,
                                        value: _selectedIds.contains(scanId),
                                        onChanged: (v) {
                                          setState(() {
                                            if (v == true) {
                                              _selectedIds.add(scanId);
                                            } else {
                                              _selectedIds.remove(scanId);
                                            }
                                          });
                                        },
                                      ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: pColor.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Score $score · ${priority.toUpperCase()}',
                                        style: TextStyle(
                                          color: pColor,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      (item['scope'] ?? '')
                                          .toString()
                                          .toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const Spacer(),
                                    if (est > 0)
                                      Text(
                                        '$_currency${est.toStringAsFixed(0)}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: tealColor,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  (item['title'] ?? '').toString(),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  (item['subtitle'] ?? '').toString(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                if (canAct) ...[
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: FilledButton.tonal(
                                      onPressed: _acting
                                          ? null
                                          : () => unawaited(
                                              _executeActions([item]),
                                            ),
                                      child: Text(
                                        (item['action_label'] ?? 'Execute')
                                            .toString(),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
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
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
                boxShadow: [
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
                        DropdownButton<String>(
                          isDense: true,
                          value: _scope,
                          underline: const SizedBox.shrink(),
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
                        const SizedBox(width: 8),
                        DropdownButton<String>(
                          isDense: true,
                          value: _priority,
                          underline: const SizedBox.shrink(),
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
                        const SizedBox(width: 8),
                        DropdownButton<int>(
                          isDense: true,
                          value: _minScore,
                          underline: const SizedBox.shrink(),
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
                        const SizedBox(width: 8),
                        DropdownButton<int>(
                          isDense: true,
                          value: _minAmount,
                          underline: const SizedBox.shrink(),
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
                        const SizedBox(width: 8),
                        DropdownButton<int>(
                          isDense: true,
                          value: _days,
                          underline: const SizedBox.shrink(),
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
                        const SizedBox(width: 8),
                        DropdownButton<String>(
                          isDense: true,
                          value: _sortBy,
                          underline: const SizedBox.shrink(),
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
                        const SizedBox(width: 8),
                        FilterChip(
                          visualDensity: VisualDensity.compact,
                          label: const Text(
                            '1-Click Only',
                            style: TextStyle(fontSize: 11),
                          ),
                          selected: _actionableOnly,
                          onSelected: (v) {
                            setState(() => _actionableOnly = v);
                            unawaited(_runScan());
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _queryCtrl,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => unawaited(_runScan()),
                          style: const TextStyle(fontSize: 12.5),
                          decoration: InputDecoration(
                            hintText: 'Scan query or tokens ("unpaid >5000", "critical", "UHID-...", "expiry")',
                            isDense: true,
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 18,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: _loading
                            ? null
                            : () => unawaited(_runScan()),
                        icon: const Icon(Icons.radar_rounded, size: 16),
                        label: const Text('Scan'),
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

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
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
