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
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _operatories = [];

  @override
  void initState() {
    super.initState();
    _loadQueue();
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
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _moveStage(
    Map<String, dynamic> item,
    String nextStage, {
    int? operatoryId,
  }) async {
    final res = await _api.put(
      ApiEndpoints.updateQueueStage,
      data: {
        'appointment_id': item['id'],
        'queue_stage': nextStage,
        if (operatoryId != null) 'operatory_id': operatoryId,
      },
    );
    if (res.statusCode != null && res.statusCode! < 300) {
      await _loadQueue();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _stageFilter == 'all'
        ? _items
        : _items.where((i) => i['queue_stage'] == _stageFilter).toList();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Scaffold(
      drawer: widget.embedded ? null : const RoleBasedDrawer(),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: widget.embedded
            ? AppLogoDrawerButton(onPressed: widget.onOpenDrawer)
            : AppLogoDrawerButton.auto(context),
        title: const Text('Chairside Queue'),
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: _stages.map((st) {
                final selected = _stageFilter == st.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(st.$2),
                    selected: selected,
                    showCheckmark: false,
                    backgroundColor: cardColor,
                    selectedColor: scheme.primary.withValues(alpha: 0.14),
                    side: BorderSide(
                      color: selected ? scheme.primary : borderColor,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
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
                    onRefresh: _loadQueue,
                    child: filtered.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 60),
                              HospitalEmptyState(
                                icon: Icons.queue_play_next_rounded,
                                title: 'No patients in this stage',
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: filtered.length,
                            itemBuilder: (_, idx) {
                              final item = filtered[idx];
                              final stage = (item['queue_stage'] ?? 'scheduled')
                                  .toString();
                              final next = _nextStage[stage];

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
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
                                        Expanded(
                                          child: Text(
                                            '${item['patient_name'] ?? 'Patient'}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        HospitalStatusBadge(
                                          label: stage
                                              .replaceAll('_', ' ')
                                              .toUpperCase(),
                                          color: scheme.primary,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${item['treatment_name'] ?? 'Consultation'} • ${item['doctor_name'] ?? ''} • ${item['appointment_time'] ?? ''}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        if (item['wait_minutes'] != null)
                                          HospitalStatusBadge(
                                            label:
                                                'Wait: ${item['wait_minutes']}m',
                                            color: AppTheme.warningColor,
                                          ),
                                        if (item['chair_minutes'] != null)
                                          HospitalStatusBadge(
                                            label:
                                                'Chair: ${item['chair_minutes']}m',
                                            color: AppTheme.tealAccent,
                                          ),
                                      ],
                                    ),
                                    if (_operatories.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      DropdownButtonFormField<int?>(
                                        initialValue: int.tryParse(
                                          '${item['operatory_id'] ?? ''}',
                                        ),
                                        isExpanded: true,
                                        decoration: const InputDecoration(
                                          labelText: 'Chair / Operatory',
                                          isDense: true,
                                        ),
                                        items: _operatories
                                            .map(
                                              (op) => DropdownMenuItem<int?>(
                                                value: int.tryParse(
                                                  '${op['id']}',
                                                ),
                                                child: Text('${op['name']}'),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (val) {
                                          if (val != null) {
                                            _moveStage(
                                              item,
                                              stage,
                                              operatoryId: val,
                                            );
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
                                            minimumSize: const Size.fromHeight(
                                              44,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          onPressed: () {
                                            HapticUtils.light();
                                            _moveStage(item, next);
                                          },
                                          icon: const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 16,
                                          ),
                                          label: Text(
                                            'Move to ${next.replaceAll('_', ' ').toUpperCase()}',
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
        ],
      ),
    );
  }
}
