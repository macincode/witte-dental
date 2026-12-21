import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/controllers/theme_controller.dart';
import '../../../core/services/dio_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../widgets/animated_timeline_widgets.dart';
import '../widgets/clinical_activity_timeline.dart';
import '../widgets/hospital_ui.dart';
import '../widgets/network_aware_widget.dart';
import '../widgets/role_based_drawer.dart';
import '../widgets/theme_aware_app_bar.dart';

/// Full-screen, search- & filter-capable virtualized timeline designed to handle
/// 1000+ appointment, clinical-op, and audit records smoothly via incremental
/// chunk rendering (`ListView.builder`).
class DedicatedTimelineScreen extends StatefulWidget {
  const DedicatedTimelineScreen({super.key});

  @override
  State<DedicatedTimelineScreen> createState() =>
      _DedicatedTimelineScreenState();
}

class _DedicatedTimelineScreenState extends State<DedicatedTimelineScreen>
    with TickerProviderStateMixin {
  static const int _pageSize = 30;

  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  late final AnimationController _entranceController;
  late final AnimationController _pulseController;

  late final ClinicalTimelineMode _mode;
  int? _doctorId;
  bool _allowAppointments = true;
  bool _allowClinicalOps = true;

  bool _isLoading = true;
  bool _hasMutated = false;
  bool _newestFirst = true;
  String _searchQuery = '';
  TimelineCategoryFilter _filter = TimelineCategoryFilter.all;
  int _visibleLimit = _pageSize;
  List<ClinicalTimelineEntry> _entries = [];
  final Set<String> _expandedKeys = <String>{};

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();

    _resolveArgsAndRole();
    _scrollController.addListener(_onScroll);
    _load();
  }

  void _resolveArgsAndRole() {
    final args = Get.arguments;
    if (args is Map) {
      final passedMode = args['mode'];
      if (passedMode is ClinicalTimelineMode) {
        _mode = passedMode;
      } else {
        _mode = _modeFromRole();
      }
      _doctorId = args['doctorId'] as int? ?? _auth.currentUser?.id;
      _allowAppointments = args['allowAppointments'] as bool? ?? true;
      _allowClinicalOps = args['allowClinicalOps'] as bool? ?? true;
      final initial = args['initialEntries'];
      if (initial is List<ClinicalTimelineEntry> && initial.isNotEmpty) {
        _entries = List<ClinicalTimelineEntry>.from(initial);
        _expandedKeys.add(_entries.first.idKey);
        _isLoading = false;
        _entranceController.forward();
      }
    } else {
      _mode = _modeFromRole();
      _doctorId = _mode == ClinicalTimelineMode.doctor
          ? _auth.currentUser?.id
          : null;
    }
  }

  ClinicalTimelineMode _modeFromRole() {
    final roleId = _auth.currentUser?.roleId;
    if (roleId == AppConstants.roleIdDoctor) return ClinicalTimelineMode.doctor;
    if (roleId == AppConstants.roleIdStaff) return ClinicalTimelineMode.staff;
    return ClinicalTimelineMode.admin;
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 320) {
      final total = _filteredEntries.length;
      if (_visibleLimit < total) {
        setState(() {
          _visibleLimit = (_visibleLimit + _pageSize).clamp(0, total);
        });
      }
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    _entranceController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_entries.isEmpty) {
      setState(() => _isLoading = true);
    }
    final built = await ClinicalTimelineRepository.fetchEntries(
      api: _api,
      mode: _mode,
      doctorId: _doctorId,
      allowAppointments: _allowAppointments,
      allowClinicalOps: _allowClinicalOps,
    );
    if (!mounted) return;
    setState(() {
      _entries = built;
      _visibleLimit = _pageSize;
      if (_expandedKeys.isEmpty && built.isNotEmpty) {
        _expandedKeys.add(built.first.idKey);
      }
      _isLoading = false;
    });
    _entranceController
      ..reset()
      ..forward();
  }

  Future<void> _updateStatus(
    Map<String, dynamic> appt,
    String newStatus,
  ) async {
    final ok = await ClinicalTimelineRepository.updateAppointmentStatus(
      api: _api,
      appt: appt,
      newStatus: newStatus,
    );
    if (ok) {
      _hasMutated = true;
      await _load();
    }
  }

  void _resetFilters() {
    HapticUtils.selection();
    _searchController.clear();
    setState(() {
      _filter = TimelineCategoryFilter.all;
      _searchQuery = '';
      _visibleLimit = _pageSize;
    });
  }

  List<ClinicalTimelineEntry> get _filteredEntries {
    final list = _entries.where((e) {
      final matchesCat = switch (_filter) {
        TimelineCategoryFilter.all => true,
        TimelineCategoryFilter.active => e.isActive,
        TimelineCategoryFilter.completed => e.isCompleted,
        TimelineCategoryFilter.rescheduled => e.isRescheduled,
        TimelineCategoryFilter.cancelled => e.isCancelled,
        TimelineCategoryFilter.operations =>
          e.kind == TimelineEntryKind.clinicalOp,
      };
      if (!matchesCat) return false;
      return e.matchesQuery(_searchQuery);
    }).toList();

    return _newestFirst ? list : list.reversed.toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final tileBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.38 : 0.45);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final filtered = _filteredEntries;
    final displayCount = filtered.length < _visibleLimit
        ? filtered.length
        : _visibleLimit;

    final subtitleText = switch (_mode) {
      ClinicalTimelineMode.doctor => 'Doctor consultation history',
      ClinicalTimelineMode.staff => 'Floor visits & clinical ops',
      ClinicalTimelineMode.admin => 'Branch visits & audit trail',
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_hasMutated);
      },
      child: NetworkAwareWidget(
        child: Scaffold(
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
                  'Clinical Timeline',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitleText,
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
                tooltip: _newestFirst ? 'Newest First' : 'Oldest First',
                icon: _newestFirst
                    ? Icons.vertical_align_top_rounded
                    : Icons.vertical_align_bottom_rounded,
                onPressed: () {
                  HapticUtils.selection();
                  setState(() {
                    _newestFirst = !_newestFirst;
                    _visibleLimit = _pageSize;
                  });
                },
              ),
              // Preserved Refresh action for reuse:
              // const SizedBox(width: 8),
              // AppBarActionButton(
              //   tooltip: 'Refresh',
              //   icon: Icons.refresh_rounded,
              //   onPressed: () {
              //     HapticUtils.light();
              //     _load();
              //   },
              // ),
              const SizedBox(width: 12),
            ],
          ),
          body: Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                decoration: BoxDecoration(
                  color: cardColor,
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HospitalSearchField(
                      controller: _searchController,
                      hintText:
                          'Search patient, doctor, diagnosis, ID, or audit...',
                      onChanged: (v) {
                        setState(() {
                          _searchQuery = v;
                          _visibleLimit = _pageSize;
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    _buildCategoryChips(
                      scheme,
                      chipBg: tileBg,
                      borderColor: borderColor,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Showing $displayCount of ${filtered.length} events • ${_newestFirst ? 'Newest first' : 'Oldest first'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (displayCount < filtered.length)
                          Text(
                            'Scroll for more',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: ClinicalTimelineRepository.primaryBlue,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : filtered.isEmpty
                    ? RefreshIndicator(
                        color: scheme.primary,
                        onRefresh: _load,
                        child: ListView(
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
                                  const HospitalEmptyState(
                                    icon: Icons.timeline_rounded,
                                    title: 'No matching timeline events',
                                    subtitle:
                                        'Try adjusting your search query or status filter.',
                                  ),
                                  if (_filter != TimelineCategoryFilter.all ||
                                      _searchQuery.trim().isNotEmpty) ...[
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
                        ),
                      )
                    : RefreshIndicator(
                        color: scheme.primary,
                        onRefresh: _load,
                        child: ListView.builder(
                          controller: _scrollController,
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
                          itemCount:
                              displayCount +
                              (displayCount < filtered.length ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index >= displayCount) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Center(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: cardColor,
                                      side: BorderSide(color: borderColor),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _visibleLimit =
                                            (_visibleLimit + _pageSize).clamp(
                                              0,
                                              filtered.length,
                                            );
                                      });
                                    },
                                    icon: const Icon(
                                      Icons.expand_more_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      'Load Next $_pageSize (${filtered.length - displayCount} remaining)',
                                    ),
                                  ),
                                ),
                              );
                            }

                            final entry = filtered[index];
                            final isFirst = index == 0;
                            final isLast = index == displayCount - 1;
                            final nextColor = !isLast
                                ? filtered[index + 1].accentColor
                                : entry.accentColor;
                            final isExpanded = _expandedKeys.contains(
                              entry.idKey,
                            );

                            return AnimatedTimelineStep(
                              key: ValueKey('ded-timeline-${entry.idKey}'),
                              index: index % _pageSize,
                              entranceAnimation: _entranceController,
                              pulseAnimation: _pulseController,
                              isFirst: isFirst,
                              isLast: isLast,
                              isExpanded: isExpanded,
                              isActiveNode: entry.isActive,
                              dotColor: entry.accentColor,
                              nextDotColor: nextColor,
                              dotIcon: entry.icon,
                              onToggle: () {
                                setState(() {
                                  if (isExpanded) {
                                    _expandedKeys.remove(entry.idKey);
                                  } else {
                                    _expandedKeys.add(entry.idKey);
                                  }
                                });
                              },
                              card: ClinicalTimelineCard(
                                entry: entry,
                                mode: _mode,
                                isExpanded: isExpanded,
                                onToggle: () {
                                  setState(() {
                                    if (isExpanded) {
                                      _expandedKeys.remove(entry.idKey);
                                    } else {
                                      _expandedKeys.add(entry.idKey);
                                    }
                                  });
                                },
                                onShowDetails: () =>
                                    ClinicalTimelineRepository.openDetailSheet(
                                      context: context,
                                      entry: entry,
                                      mode: _mode,
                                      onMarkInProgress: () => _updateStatus(
                                        entry.raw,
                                        'In Progress',
                                      ),
                                      onMarkCompleted: () =>
                                          _updateStatus(entry.raw, 'Completed'),
                                    ),
                                onMarkInProgress: () =>
                                    _updateStatus(entry.raw, 'In Progress'),
                                onMarkCompleted: () =>
                                    _updateStatus(entry.raw, 'Completed'),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChips(
    ColorScheme scheme, {
    required Color chipBg,
    required Color borderColor,
  }) {
    final activeCount = _entries.where((e) => e.isActive).length;
    final completedCount = _entries.where((e) => e.isCompleted).length;
    final reschedCount = _entries.where((e) => e.isRescheduled).length;
    final cancelCount = _entries.where((e) => e.isCancelled).length;
    final opsCount = _entries
        .where((e) => e.kind == TimelineEntryKind.clinicalOp)
        .length;

    final chips = <(TimelineCategoryFilter, String, int)>[
      (TimelineCategoryFilter.all, 'All', _entries.length),
      (TimelineCategoryFilter.active, 'Active', activeCount),
      (TimelineCategoryFilter.completed, 'Completed', completedCount),
      if (reschedCount > 0)
        (TimelineCategoryFilter.rescheduled, 'Rescheduled', reschedCount),
      if (cancelCount > 0)
        (TimelineCategoryFilter.cancelled, 'Cancelled', cancelCount),
      if (_mode != ClinicalTimelineMode.doctor && opsCount > 0)
        (TimelineCategoryFilter.operations, 'Ops & Audit', opsCount),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: chips.map((c) {
          final selected = _filter == c.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selected: selected,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              label: Text('${c.$2} (${c.$3})'),
              selectedColor: ClinicalTimelineRepository.primaryBlue.withValues(
                alpha: 0.16,
              ),
              backgroundColor: chipBg,
              side: BorderSide(
                color: selected
                    ? ClinicalTimelineRepository.primaryBlue
                    : borderColor,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected
                    ? ClinicalTimelineRepository.primaryBlue
                    : scheme.onSurface,
              ),
              onSelected: (_) {
                HapticUtils.selection();
                setState(() {
                  _filter = c.$1;
                  _visibleLimit = _pageSize;
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }
}
