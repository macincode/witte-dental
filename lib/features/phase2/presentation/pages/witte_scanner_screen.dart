import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class WitteScannerScreen extends StatefulWidget {
  const WitteScannerScreen({super.key});

  @override
  State<WitteScannerScreen> createState() => _WitteScannerScreenState();
}

class _WitteScannerScreenState extends State<WitteScannerScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  static const List<Map<String, String>> _scopes = [
    {'id': 'all', 'label': 'All'},
    {'id': 'revenue', 'label': 'Revenue'},
    {'id': 'crm', 'label': 'CRM'},
    {'id': 'clinical', 'label': 'Clinical'},
    {'id': 'inventory', 'label': 'Inventory'},
    {'id': 'compliance', 'label': 'Compliance'},
  ];

  bool _loading = true;
  bool _acting = false;
  String _scope = 'all';
  int _days = 30;
  String _currency = '₹';
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _items = [];
  final Set<String> _selectedIds = {};
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_runScan());
    });
    _runScan();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    super.dispose();
  }

  Future<void> _runScan() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get(
        ApiEndpoints.scannerScan,
        queryParameters: {'scope': _scope, 'days': _days},
      );
      if (res.data is Map && res.data['status'] == true) {
        final d = res.data as Map;
        if (d['meta'] is Map) {
          _currency = ((d['meta'] as Map)['currency_symbol'] ?? '₹').toString();
        }
        if (d['summary'] is Map) {
          _summary = Map<String, dynamic>.from(d['summary'] as Map);
        }
        _items = ((d['items'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _selectedIds.clear();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Witte Scanner',
          'Could not complete branch scan.',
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
    final scheme = Theme.of(context).colorScheme;
    final actionable = _items
        .where(
          (i) => i['action_type'] != null && i['action_type'] != 'open_module',
        )
        .toList();

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text(
          'Witte Scanner',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'AI Clinical Co-Pilot',
            icon: const Icon(Icons.auto_awesome_rounded),
            onPressed: () => Get.toNamed(AppConstants.witteCopilotRoute),
          ),
          IconButton(
            tooltip: 'Re-Scan',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : () => unawaited(_runScan()),
          ),
        ],
      ),
      body: Column(
        children: [
          // KPI Summary Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                _KpiTile(
                  label: 'Findings',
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
                  label: 'Value at Risk',
                  value:
                      '$_currency${((_summary['value_at_risk'] ?? 0) as num).toStringAsFixed(0)}',
                  color: Colors.teal.shade700,
                ),
              ],
            ),
          ),

          // Scope filter chips + timeframe selector
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _scopes.map((sc) {
                        final id = sc['id']!;
                        final selected = _scope == id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(
                            label: Text(
                              sc['label']!,
                              style: const TextStyle(fontSize: 12),
                            ),
                            selected: selected,
                            onSelected: (_) {
                              setState(() => _scope = id);
                              unawaited(_runScan());
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                DropdownButton<int>(
                  value: _days,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(
                      value: 7,
                      child: Text('7d', style: TextStyle(fontSize: 12)),
                    ),
                    DropdownMenuItem(
                      value: 30,
                      child: Text('30d', style: TextStyle(fontSize: 12)),
                    ),
                    DropdownMenuItem(
                      value: 90,
                      child: Text('90d', style: TextStyle(fontSize: 12)),
                    ),
                    DropdownMenuItem(
                      value: 365,
                      child: Text('365d', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _days = v);
                      unawaited(_runScan());
                    }
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 4),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                ? Center(
                    child: Text(
                      'Clean scan! No risks in $_scope scope (${_days}d).',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _runScan,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 80),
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

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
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
                                          color: Colors.teal.shade700,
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
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: _selectedIds.isNotEmpty
          ? FloatingActionButton.extended(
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
              icon: const Icon(Icons.bolt_rounded),
              label: Text('Execute ${_selectedIds.length}'),
            )
          : null,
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
