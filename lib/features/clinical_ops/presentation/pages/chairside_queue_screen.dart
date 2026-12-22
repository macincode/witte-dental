import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class ChairsideQueueScreen extends StatefulWidget {
  const ChairsideQueueScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  final bool embedded;
  final VoidCallback? onOpenDrawer;

  @override
  State<ChairsideQueueScreen> createState() => _ChairsideQueueScreenState();
}

class _ChairsideQueueScreenState extends State<ChairsideQueueScreen> {
  static const _stages = [
    ('all', 'All'),
    ('scheduled', 'Scheduled'),
    ('checked_in', 'Checked In'),
    ('waiting', 'Waiting'),
    ('in_chair', 'In Chair'),
    ('billing', 'Billing'),
    ('completed', 'Completed'),
  ];

  static const _pipelineStages = [
    'scheduled',
    'checked_in',
    'waiting',
    'in_chair',
    'billing',
    'completed',
  ];

  static const _nextStage = {
    'scheduled': 'checked_in',
    'checked_in': 'waiting',
    'waiting': 'in_chair',
    'in_chair': 'billing',
    'billing': 'completed',
  };

  final ApiServices _api = Get.find<ApiServices>();
  DateTime _selectedDate = DateTime.now();
  String _stageFilter = 'all';
  String _searchQuery = '';
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _operatories = [];

  @override
  void initState() {
    super.initState();
    _loadQueue();
  }

  bool _isPureDark(BuildContext context) {
    return (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
  }

  Color _stageColor(String stage, ColorScheme scheme) {
    switch (stage) {
      case 'checked_in':
      case 'waiting':
        return AppTheme.warningColor;
      case 'in_chair':
        return AppTheme.tealAccent;
      case 'billing':
        return scheme.primary;
      case 'completed':
        return AppTheme.successColor;
      default:
        return scheme.primary;
    }
  }

  Future<void> _loadQueue() async {
    setState(() => _loading = true);
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    try {
      final res = await _api.get(
        ApiEndpoints.queueBoard,
        queryParameters: {'date': dateStr},
      );
      final body = res.data;
      if (body is Map && body['data'] is Map && mounted) {
        final d = body['data'] as Map;
        setState(() {
          _items = ((d['items'] as List?) ?? [])
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
          _operatories = ((d['operatories'] as List?) ?? [])
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        });
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Chairside Queue',
          'Could not load chairside queue.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _moveStage(
    Map<String, dynamic> item,
    String nextStage, {
    int? operatoryId,
  }) async {
    try {
      final res = await _api.put(
        ApiEndpoints.updateQueueStage,
        data: {
          'appointment_id': item['id'],
          'queue_stage': nextStage,
          if (operatoryId != null) 'operatory_id': operatoryId,
        },
      );
      if (res.statusCode != null && res.statusCode! < 300) {
        HapticUtils.medium();
        await _loadQueue();
      } else {
        Get.snackbar(
          'Chairside Queue',
          'Unable to update stage.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      Get.snackbar(
        'Chairside Queue',
        'Network error updating stage.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _reorderStage(
    List<Map<String, dynamic>> stageItems,
    int oldIndex,
    int newIndex,
  ) async {
    final targetIndex = newIndex > oldIndex ? newIndex - 1 : newIndex;
    final reordered = List<Map<String, dynamic>>.from(stageItems);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(targetIndex, moved);
    final orderedIds = reordered.map((e) => e['id']).toList();
    setState(() {
      final others = _items
          .where((i) => i['queue_stage'] != _stageFilter)
          .toList();
      _items = [...others, ...reordered];
    });
    try {
      final res = await _api.put(
        ApiEndpoints.queueReorder,
        data: {'stage': _stageFilter, 'ordered_ids': orderedIds},
      );
      if (res.statusCode != null && res.statusCode! < 300) {
        await _loadQueue();
      }
    } catch (_) {}
  }

  List<Map<String, dynamic>> get _filteredItems {
    final q = _searchQuery.trim().toLowerCase();
    return _items.where((i) {
      if (_stageFilter != 'all' && i['queue_stage'] != _stageFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${i['patient_name'] ?? ''} ${i['treatment_name'] ?? ''} ${i['doctor_name'] ?? ''} ${i['operatory_name'] ?? ''} ${i['appointment_time'] ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  int _countForStage(String stageId) {
    if (stageId == 'all') return _items.length;
    return _items.where((i) => i['queue_stage'] == stageId).length;
  }

  void _openItemDetail(BuildContext context, Map<String, dynamic> item) {
    final stage = (item['queue_stage'] ?? 'scheduled').toString();
    final next = _nextStage[stage];
    final patientName = (item['patient_name'] ?? 'Patient').toString();
    final treatment = (item['treatment_name'] ?? 'Consultation').toString();
    final doctor = (item['doctor_name'] ?? 'Assigned Dentist').toString();
    final time = (item['appointment_time'] ?? '-').toString();
    final opId = int.tryParse('${item['operatory_id'] ?? ''}');
    final opName = _operatories
        .where((o) => int.tryParse('${o['id']}') == opId)
        .map((o) => '${o['name']}')
        .firstOrNull;

    HospitalDetailSheet.show(
      context,
      title: patientName,
      subtitle: treatment,
      badge: stage.replaceAll('_', ' ').toUpperCase(),
      icon: Icons.queue_play_next_rounded,
      fields: [
        HospitalDetailField(
          label: 'Clinician',
          value: doctor,
          icon: Icons.medical_services_outlined,
        ),
        HospitalDetailField(
          label: 'Appointment Slot',
          value: time,
          icon: Icons.schedule_rounded,
        ),
        if (opName != null && opName.isNotEmpty)
          HospitalDetailField(
            label: 'Chair / Operatory',
            value: opName,
            icon: Icons.chair_alt_rounded,
          ),
        if (item['wait_minutes'] != null)
          HospitalDetailField(
            label: 'Wait Duration',
            value: '${item['wait_minutes']} minutes',
            icon: Icons.hourglass_bottom_rounded,
          ),
        if (item['chair_minutes'] != null)
          HospitalDetailField(
            label: 'Chair Duration',
            value: '${item['chair_minutes']} minutes',
            icon: Icons.timer_outlined,
          ),
      ],
      actions: next != null
          ? [
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  unawaited(_moveStage(item, next));
                },
                icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                label: Text(
                  'Move to ${next.replaceAll('_', ' ').toUpperCase()}',
                ),
              ),
            ]
          : const [],
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final chevronBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.45 : 0.55,
          );

    final waitingCount = _items
        .where(
          (i) =>
              i['queue_stage'] == 'waiting' || i['queue_stage'] == 'checked_in',
        )
        .length;
    final inChairCount = _countForStage('in_chair');
    final completedOrBilling =
        _countForStage('billing') + _countForStage('completed');
    final dateLabel = DateFormat('dd MMM yyyy').format(_selectedDate);
    final canReorder = _stageFilter != 'all' && _searchQuery.trim().isEmpty;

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
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Chairside Queue',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '$dateLabel • ${_items.length} queued',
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
            icon: Icons.calendar_today_rounded,
            tooltip: 'Filter Date',
            onPressed: () async {
              HapticUtils.selection();
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime.now().subtract(const Duration(days: 30)),
                lastDate: DateTime.now().add(const Duration(days: 60)),
              );
              if (picked != null) {
                setState(() => _selectedDate = picked);
                await _loadQueue();
              }
            },
          ),
          // Preserved Refresh action for reuse:
          // const SizedBox(width: 8),
          // AppBarActionButton(
          //   icon: Icons.refresh_rounded,
          //   tooltip: 'Refresh',
          //   onPressed: () {
          //     HapticUtils.light();
          //     _loadQueue();
          //   },
          // ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              children: [
                _QueueKpiStrip(
                  items: [
                    ('Total', _items.length, scheme.primary),
                    ('Waiting', waitingCount, AppTheme.warningColor),
                    ('In Chair', inChairCount, AppTheme.tealAccent),
                    ('Billing/Done', completedOrBilling, AppTheme.successColor),
                  ],
                  cardColor: cardColor,
                  borderColor: borderColor,
                ),
                const SizedBox(height: 10),
                HospitalSearchField(
                  hintText: 'Search patient, procedure, doctor, or chair...',
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              children: _stages.map((st) {
                final selected = _stageFilter == st.$1;
                final count = _countForStage(st.$1);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('${st.$2} ($count)'),
                    selected: selected,
                    showCheckmark: false,
                    backgroundColor: cardColor,
                    selectedColor: scheme.primary.withValues(alpha: 0.16),
                    side: BorderSide(
                      color: selected ? scheme.primary : borderColor,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? scheme.primary : scheme.onSurface,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onSelected: (_) {
                      HapticUtils.selection();
                      setState(() => _stageFilter = st.$1);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: scheme.primary,
                    onRefresh: _loadQueue,
                    child: filtered.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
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
                                child: HospitalEmptyState(
                                  icon: Icons.queue_play_next_rounded,
                                  title: 'No patients in this stage',
                                  subtitle: _searchQuery.trim().isNotEmpty
                                      ? 'Try clearing your search or switching stages.'
                                      : 'Patients scheduled for $dateLabel will appear here.',
                                ),
                              ),
                            ],
                          )
                        : canReorder
                        ? ReorderableListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                            itemCount: filtered.length,
                            onReorder: (oldIndex, newIndex) =>
                                _reorderStage(filtered, oldIndex, newIndex),
                            itemBuilder: (_, idx) {
                              final item = filtered[idx];
                              return KeyedSubtree(
                                key: ValueKey('q_${item['id']}'),
                                child: _buildQueueCard(
                                  context,
                                  item,
                                  showDragHandle: true,
                                  pureDark: pureDark,
                                  cardColor: cardColor,
                                  borderColor: borderColor,
                                  chevronBg: chevronBg,
                                ),
                              );
                            },
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                            itemCount: filtered.length,
                            itemBuilder: (_, idx) => _buildQueueCard(
                              context,
                              filtered[idx],
                              pureDark: pureDark,
                              cardColor: cardColor,
                              borderColor: borderColor,
                              chevronBg: chevronBg,
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueCard(
    BuildContext context,
    Map<String, dynamic> item, {
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
    required Color chevronBg,
    bool showDragHandle = false,
  }) {
    final stage = (item['queue_stage'] ?? 'scheduled').toString();
    final stageIdx = _pipelineStages.indexOf(stage);
    final next = _nextStage[stage];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stageColor = _stageColor(stage, scheme);
    final patientName = (item['patient_name'] ?? 'Patient').toString();
    final initial = patientName.trim().isNotEmpty
        ? patientName.trim()[0].toUpperCase()
        : 'P';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.selection();
            _openItemDetail(context, item);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (showDragHandle) ...[
                      Icon(
                        Icons.drag_indicator_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: stageColor.withValues(
                          alpha: pureDark ? 0.22 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initial,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: stageColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patientName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item['treatment_name'] ?? 'Consultation'} • ${item['doctor_name'] ?? ''} • ${item['appointment_time'] ?? ''}',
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
                    HospitalStatusBadge(
                      label: stage.replaceAll('_', ' ').toUpperCase(),
                      color: stageColor,
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: chevronBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 17,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: _pipelineStages.asMap().entries.map((entry) {
                    final done = stageIdx >= entry.key;
                    return Expanded(
                      child: Container(
                        height: 4,
                        margin: EdgeInsets.only(
                          right: entry.key < _pipelineStages.length - 1 ? 4 : 0,
                        ),
                        decoration: BoxDecoration(
                          color: done
                              ? stageColor
                              : borderColor.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (item['wait_minutes'] != null ||
                    item['chair_minutes'] != null) ...[
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (item['wait_minutes'] != null)
                        HospitalStatusBadge(
                          label: 'Wait: ${item['wait_minutes']}m',
                          color: AppTheme.warningColor,
                        ),
                      if (item['chair_minutes'] != null)
                        HospitalStatusBadge(
                          label: 'Chair: ${item['chair_minutes']}m',
                          color: AppTheme.tealAccent,
                        ),
                    ],
                  ),
                ],
                if (_operatories.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: int.tryParse('${item['operatory_id'] ?? ''}'),
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Chair / Operatory',
                      prefixIcon: Icon(Icons.chair_alt_rounded, size: 18),
                      isDense: true,
                    ),
                    items: _operatories
                        .map(
                          (op) => DropdownMenuItem<int?>(
                            value: int.tryParse('${op['id']}'),
                            child: Text(
                              '${op['name']}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        _moveStage(item, stage, operatoryId: val);
                      }
                    },
                  ),
                ],
                if (next != null) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        HapticUtils.light();
                        _moveStage(item, next);
                      },
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: Text(
                        'Move to ${next.replaceAll('_', ' ').toUpperCase()}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QueueKpiStrip extends StatelessWidget {
  const _QueueKpiStrip({
    required this.items,
    required this.cardColor,
    required this.borderColor,
  });

  final List<(String, int, Color)> items;
  final Color cardColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Text(
                    '${items[i].$2}',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: items[i].$3,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    items[i].$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
