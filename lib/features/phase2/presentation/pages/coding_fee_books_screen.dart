import 'dart:async' show unawaited;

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

class CodingFeeBooksScreen extends StatefulWidget {
  const CodingFeeBooksScreen({super.key});

  @override
  State<CodingFeeBooksScreen> createState() => _CodingFeeBooksScreenState();
}

class _CodingFeeBooksScreenState extends State<CodingFeeBooksScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  late TabController _tabController;

  bool _loading = true;
  String _systemFilter = 'ALL';
  String _search = '';
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _codes = [];
  List<Map<String, dynamic>> _feeBooks = [];
  List<Map<String, dynamic>> _procedures = [];
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_loadOverview());
    });
    _loadOverview();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadOverview() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get(
        '${ApiEndpoints.codingFeeBooks}/overview',
        queryParameters: {
          if (_systemFilter != 'ALL') 'system': _systemFilter,
          if (_search.trim().isNotEmpty) 'search': _search.trim(),
        },
      );
      if (res.data is Map && res.data['data'] is Map) {
        final d = res.data['data'] as Map;
        _codes = ((d['codes'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _feeBooks = ((d['fee_books'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _procedures = ((d['procedures'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Coding & Fee Books',
          'Could not load clinical codes and fee schedules.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openMapProcedureSheet(Map<String, dynamic> proc) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MapProcedureSheet(api: _api, proc: proc),
    );
    if (saved == true && mounted) unawaited(_loadOverview());
  }

  Future<void> _openCreateBookSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CreateFeeBookSheet(api: _api),
    );
    if (saved == true && mounted) unawaited(_loadOverview());
  }

  Color _systemColor(String system, ColorScheme scheme) {
    switch (system.trim().toUpperCase()) {
      case 'ICD-10':
        return AppTheme.tealAccent;
      case 'SNODENT':
        return AppTheme.tertiaryColor;
      case 'CDT':
      default:
        return scheme.primary;
    }
  }

  Color _tierColor(String tier, ColorScheme scheme) {
    switch (tier.trim().toLowerCase()) {
      case 'corporate':
        return AppTheme.tertiaryColor;
      case 'insurance':
        return AppTheme.tealAccent;
      case 'branch':
        return AppTheme.warningColor;
      default:
        return scheme.primary;
    }
  }

  void _openCodeDetail(Map<String, dynamic> c, String sym) {
    final sys = (c['code_system'] ?? 'CDT').toString().trim();
    final fee = double.tryParse('${c['default_fee'] ?? 0}') ?? 0;
    final exempt = c['gst_exempt'] == true || c['gst_exempt'] == 1;

    HospitalDetailSheet.show(
      context,
      title: '${c['code'] ?? ''} · ${c['title'] ?? 'Clinical Code'}',
      subtitle: '$sys • ${c['category'] ?? 'General'}',
      badge: exempt ? 'Exempt 0%' : 'Taxable',
      icon: Icons.menu_book_rounded,
      fields: [
        HospitalDetailField(
          label: 'Coding System',
          value: sys,
          icon: Icons.code_rounded,
        ),
        HospitalDetailField(
          label: 'Category',
          value: (c['category'] ?? 'General').toString(),
          icon: Icons.category_outlined,
        ),
        HospitalDetailField(
          label: 'SAC / HSN Code',
          value: (c['gst_sac'] ?? '999312').toString(),
          icon: Icons.receipt_long_outlined,
        ),
        HospitalDetailField(
          label: 'Default Tariff',
          value: fee > 0 ? '$sym${fee.round()}' : 'As per procedure',
          icon: Icons.payments_outlined,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sym = _auth.currencySymbol;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final headerColor = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surface;
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final canEdit = _auth.isSuperAdmin || _auth.isAdmin || _auth.isStaff;

    final query = _search.trim().toLowerCase();
    final visibleCodes = _codes.where((c) {
      final sys = (c['code_system'] ?? 'CDT').toString().trim().toUpperCase();
      final matchesSys = _systemFilter == 'ALL' || sys == _systemFilter;
      if (!matchesSys) return false;
      if (query.isEmpty) return true;
      final code = (c['code'] ?? '').toString().toLowerCase();
      final title = (c['title'] ?? '').toString().toLowerCase();
      final cat = (c['category'] ?? '').toString().toLowerCase();
      return code.contains(query) || title.contains(query) || cat.contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        backgroundColor: headerColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Coding & Fee Books',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'CDT, ICD-10 & procedure fee schedules',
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
        //     icon: Icons.refresh_rounded,
        //     tooltip: 'Refresh',
        //     onPressed: () {
        //       HapticUtils.light();
        //       _loadOverview();
        //     },
        //   ),
        //   const SizedBox(width: 12),
        // ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight + 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TabBar(
                controller: _tabController,
                dividerColor: Colors.transparent,
                labelColor: isDark
                    ? Color.lerp(scheme.primary, Colors.white, 0.25)
                    : scheme.primary,
                unselectedLabelColor: scheme.onSurfaceVariant,
                indicatorColor: scheme.primary,
                indicatorWeight: 2.5,
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
                tabs: const [
                  Tab(text: 'Codes'),
                  Tab(text: 'Fee Books'),
                  Tab(text: 'Mapping'),
                ],
              ),
              Divider(
                height: 1,
                thickness: 0.8,
                color: borderColor.withValues(alpha: 0.65),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              onPressed: () {
                HapticUtils.light();
                _openCreateBookSheet();
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'New Fee Book',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                // Tab 0: CDT / ICD-10 / SNODENT Catalog
                Column(
                  children: [
                    Container(
                      color: headerColor,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Column(
                        children: [
                          TextField(
                            controller: _searchCtrl,
                            onChanged: (v) => setState(() => _search = v),
                            onSubmitted: (v) {
                              setState(() => _search = v);
                              _loadOverview();
                            },
                            decoration: InputDecoration(
                              hintText:
                                  'Search D2391, K02.9, Extraction...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              isDense: true,
                              fillColor: pureDark
                                  ? AppTheme.pureDarkBackgroundColor
                                  : (isDark
                                        ? scheme.surfaceContainerHighest
                                        : AppTheme.lightThemeBackgroundColor
                                              .withValues(alpha: 0.7)),
                              suffixIcon: _search.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear search',
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => _search = '');
                                        _loadOverview();
                                      },
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 40,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.only(bottom: 4),
                              itemCount: 4,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (_, idx) {
                                const systems = [
                                  'ALL',
                                  'CDT',
                                  'ICD-10',
                                  'SNODENT',
                                ];
                                final sys = systems[idx];
                                final selected = _systemFilter == sys;
                                final sysTone = sys == 'ALL'
                                    ? scheme.primary
                                    : _systemColor(sys, scheme);
                                final chipInk = selected
                                    ? (isDark
                                          ? Color.lerp(
                                              sysTone,
                                              Colors.white,
                                              0.25,
                                            )!
                                          : sysTone)
                                    : scheme.onSurface;
                                return ChoiceChip(
                                  label: Text(
                                    sys == 'ALL' ? 'All Systems' : sys,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: chipInk,
                                    ),
                                  ),
                                  selected: selected,
                                  showCheckmark: false,
                                  backgroundColor: pureDark
                                      ? AppTheme.pureDarkContainerHigh
                                      : headerColor,
                                  selectedColor: sysTone.withValues(
                                    alpha: isDark ? 0.22 : 0.12,
                                  ),
                                  side: BorderSide(
                                    color: selected ? sysTone : borderColor,
                                    width: selected ? 1.3 : 1,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  onSelected: (_) {
                                    HapticUtils.selection();
                                    setState(() => _systemFilter = sys);
                                    _loadOverview();
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      thickness: 0.8,
                      color: borderColor.withValues(alpha: 0.45),
                    ),
                    Expanded(
                      child: visibleCodes.isEmpty
                          ? RefreshIndicator(
                              onRefresh: _loadOverview,
                              child: ListView(
                                physics:
                                    const AlwaysScrollableScrollPhysics(),
                                children: [
                                  const SizedBox(height: 60),
                                  HospitalEmptyState(
                                    icon: Icons.menu_book_outlined,
                                    title: 'No matching clinical codes',
                                    subtitle:
                                        _search.isNotEmpty ||
                                            _systemFilter != 'ALL'
                                        ? 'Try clearing your search or system filter.'
                                        : 'Clinical code catalog is empty.',
                                    action:
                                        _search.isNotEmpty ||
                                            _systemFilter != 'ALL'
                                        ? OutlinedButton.icon(
                                            onPressed: () {
                                              _searchCtrl.clear();
                                              setState(() {
                                                _search = '';
                                                _systemFilter = 'ALL';
                                              });
                                              _loadOverview();
                                            },
                                            icon: const Icon(
                                              Icons.filter_alt_off_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('Clear Filters'),
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _loadOverview,
                              child: ListView.builder(
                                physics: const AlwaysScrollableScrollPhysics(
                                  parent: BouncingScrollPhysics(),
                                ),
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  16,
                                  88,
                                ),
                                itemCount: visibleCodes.length,
                                itemBuilder: (_, idx) {
                                  final c = visibleCodes[idx];
                                  return _buildCodeCard(
                                    context,
                                    c,
                                    sym: sym,
                                    isDark: isDark,
                                    pureDark: pureDark,
                                    cardColor: cardColor,
                                    borderColor: borderColor,
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                ),

                // Tab 1: Multi-Tier Fee Books
                if (_feeBooks.isEmpty)
                  RefreshIndicator(
                    onRefresh: _loadOverview,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 60),
                        HospitalEmptyState(
                          icon: Icons.layers_outlined,
                          title: 'No fee books configured yet',
                          subtitle:
                              'Create branch, insurance, or corporate tariff tiers.',
                          action: canEdit
                              ? FilledButton.icon(
                                  onPressed: _openCreateBookSheet,
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('New Fee Book'),
                                )
                              : null,
                        ),
                      ],
                    ),
                  )
                else
                  RefreshIndicator(
                    onRefresh: _loadOverview,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                      itemCount: _feeBooks.length,
                      itemBuilder: (_, idx) {
                        final b = _feeBooks[idx];
                        return _buildFeeBookCard(
                          context,
                          b,
                          sym: sym,
                          isDark: isDark,
                          pureDark: pureDark,
                          cardColor: cardColor,
                          borderColor: borderColor,
                        );
                      },
                    ),
                  ),

                // Tab 2: Procedure Coding Map
                if (_procedures.isEmpty)
                  RefreshIndicator(
                    onRefresh: _loadOverview,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 60),
                        HospitalEmptyState(
                          icon: Icons.link_outlined,
                          title: 'No treatment procedures found',
                          subtitle:
                              'Mapped clinical procedures will appear here.',
                        ),
                      ],
                    ),
                  )
                else
                  RefreshIndicator(
                    onRefresh: _loadOverview,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                      itemCount: _procedures.length,
                      itemBuilder: (_, idx) {
                        final p = _procedures[idx];
                        return _buildMappingCard(
                          context,
                          p,
                          canEdit: canEdit,
                          isDark: isDark,
                          pureDark: pureDark,
                          cardColor: cardColor,
                          borderColor: borderColor,
                        );
                      },
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildCodeCard(
    BuildContext context,
    Map<String, dynamic> c, {
    required String sym,
    required bool isDark,
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sys = (c['code_system'] ?? 'CDT').toString().trim();
    final sysShort = sys.length >= 3
        ? sys.substring(0, 3).toUpperCase()
        : (sys.isNotEmpty ? sys.toUpperCase() : 'CDT');
    final sysTone = _systemColor(sys, scheme);
    final fee = double.tryParse('${c['default_fee'] ?? 0}') ?? 0;
    final exempt = c['gst_exempt'] == true || c['gst_exempt'] == 1;
    final sac = (c['gst_sac'] ?? '999312').toString();
    final category = (c['category'] ?? 'General').toString().trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.light();
            _openCodeDetail(c, sym);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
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
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sysTone.withValues(
                          alpha: isDark ? 0.18 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: sysTone.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Text(
                        sysShort,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? Color.lerp(sysTone, Colors.white, 0.25)
                              : sysTone,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${c['code'] ?? ''} · ${c['title'] ?? ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$category • SAC $sac',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (fee > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(
                            alpha: isDark ? 0.18 : 0.1,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$sym${fee.round()}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? Color.lerp(
                                    scheme.primary,
                                    Colors.white,
                                    0.25,
                                  )
                                : scheme.primary,
                          ),
                        ),
                      ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    HospitalStatusBadge(
                      label: exempt ? 'GST Exempt 0%' : 'Taxable',
                      color: exempt
                          ? AppTheme.successColor
                          : AppTheme.warningColor,
                    ),
                    const Spacer(),
                    Text(
                      sys,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isDark
                            ? Color.lerp(sysTone, Colors.white, 0.25)
                            : sysTone,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeeBookCard(
    BuildContext context,
    Map<String, dynamic> b, {
    required String sym,
    required bool isDark,
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = (b['items'] is List)
        ? (b['items'] as List).whereType<Map>().toList()
        : const <Map>[];
    final tier = (b['tier_type'] ?? 'standard').toString().trim();
    final tierTone = _tierColor(tier, scheme);
    final payer = (b['payer_name'] ?? '').toString().trim();
    final discount = b['discount_pct'] ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tierTone.withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tierTone.withValues(alpha: 0.28)),
            ),
            child: Icon(
              Icons.layers_rounded,
              color: isDark
                  ? Color.lerp(tierTone, Colors.white, 0.25)
                  : tierTone,
              size: 20,
            ),
          ),
          title: Text(
            '${b['name'] ?? 'Schedule'}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 14.5,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                HospitalStatusBadge(
                  label: tier.toUpperCase(),
                  color: tierTone,
                ),
                Text(
                  '$discount% tier off • ${items.length} overrides${payer.isNotEmpty ? ' • $payer' : ''}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          children: items.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: pureDark
                            ? AppTheme.pureDarkBackgroundColor
                            : scheme.surfaceContainerHighest.withValues(
                                alpha: isDark ? 0.5 : 0.45,
                              ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Base tariff rules apply automatically with $discount% tier discount.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ]
              : [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: pureDark
                            ? AppTheme.pureDarkBackgroundColor
                            : scheme.surfaceContainerHighest.withValues(
                                alpha: isDark ? 0.45 : 0.4,
                              ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: items
                            .map(
                              (it) => ListTile(
                                dense: true,
                                title: Text(
                                  '${it['item_name'] ?? ''}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  'Code: ${it['code'] ?? '—'}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                trailing: Text(
                                  '$sym${it['fee'] ?? 0}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                ],
        ),
      ),
    );
  }

  Widget _buildMappingCard(
    BuildContext context,
    Map<String, dynamic> p, {
    required bool canEdit,
    required bool isDark,
    required bool pureDark,
    required Color cardColor,
    required Color borderColor,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cdt = (p['cdt_code'] ?? '').toString().trim();
    final icd = (p['icd10_code'] ?? '').toString().trim();
    final sno = (p['snodent_code'] ?? '').toString().trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: canEdit
              ? () {
                  HapticUtils.light();
                  _openMapProcedureSheet(p);
                }
              : null,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(
                          alpha: isDark ? 0.18 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.link_rounded,
                        size: 18,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${p['treatment_procedure'] ?? 'Procedure'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (canEdit) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.edit_outlined,
                        size: 17,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: pureDark
                        ? AppTheme.pureDarkBackgroundColor
                        : scheme.surfaceContainerHighest.withValues(
                            alpha: isDark ? 0.5 : 0.45,
                          ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _CodeMapCell(
                          label: 'CDT',
                          code: cdt,
                          accent: scheme.primary,
                        ),
                      ),
                      Expanded(
                        child: _CodeMapCell(
                          label: 'ICD-10',
                          code: icd,
                          accent: AppTheme.tealAccent,
                        ),
                      ),
                      Expanded(
                        child: _CodeMapCell(
                          label: 'SNODENT',
                          code: sno,
                          accent: AppTheme.tertiaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CodeMapCell extends StatelessWidget {
  const _CodeMapCell({
    required this.label,
    required this.code,
    required this.accent,
  });

  final String label;
  final String code;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasCode = code.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 10.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          hasCode ? code : '—',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: hasCode
                ? (isDark ? Color.lerp(accent, Colors.white, 0.25) : accent)
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _CreateFeeBookSheet extends StatefulWidget {
  const _CreateFeeBookSheet({required this.api});
  final ApiServices api;

  @override
  State<_CreateFeeBookSheet> createState() => _CreateFeeBookSheetState();
}

class _CreateFeeBookSheetState extends State<_CreateFeeBookSheet> {
  final _nameCtrl = TextEditingController();
  final _discCtrl = TextEditingController(text: '10');
  final _payerCtrl = TextEditingController();
  String _tierType = 'corporate';
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _discCtrl.dispose();
    _payerCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final res = await widget.api.post(
        '${ApiEndpoints.codingFeeBooks}/fee-books',
        data: {
          'name': _nameCtrl.text.trim(),
          'tier_type': _tierType,
          'payer_name': _payerCtrl.text.trim(),
          'discount_pct': double.tryParse(_discCtrl.text.trim()) ?? 0,
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        if (mounted) Navigator.pop(context, true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fieldStyle = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500);

    return HospitalFormSheetScaffold(
      title: 'New Multi-Tier Fee Book',
      subtitle: 'Configure branch, insurance, or corporate tariffs',
      icon: Icons.layers_rounded,
      submitLabel: 'Create Fee Book',
      isSubmitting: _saving,
      onSubmit: _save,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const HospitalFormSectionHeader(
            title: 'Schedule & Tier Details',
            icon: Icons.tune_rounded,
            topPadding: 0,
          ),
          TextField(
            controller: _nameCtrl,
            style: fieldStyle,
            decoration: hospitalFormDecoration(
              context,
              labelText: 'Fee Book Name *',
              hintText: 'e.g. Corporate Wellness 2026',
              prefixIcon: Icons.layers_outlined,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String>(
                  style: fieldStyle,
                  isExpanded: true,
                  initialValue: _tierType,
                  decoration: hospitalFormDecoration(
                    context,
                    labelText: 'Tier Type',
                    prefixIcon: Icons.category_outlined,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'standard',
                      child: Text('Standard', overflow: TextOverflow.ellipsis),
                    ),
                    DropdownMenuItem(
                      value: 'branch',
                      child: Text('Branch', overflow: TextOverflow.ellipsis),
                    ),
                    DropdownMenuItem(
                      value: 'insurance',
                      child: Text('Insurance', overflow: TextOverflow.ellipsis),
                    ),
                    DropdownMenuItem(
                      value: 'corporate',
                      child: Text('Corporate', overflow: TextOverflow.ellipsis),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _tierType = v);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _discCtrl,
                  style: fieldStyle,
                  keyboardType: TextInputType.number,
                  decoration: hospitalFormDecoration(
                    context,
                    labelText: 'Discount %',
                    prefixIcon: Icons.percent_rounded,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _payerCtrl,
            style: fieldStyle,
            decoration: hospitalFormDecoration(
              context,
              labelText: 'Corporate / Insurance Payer (Optional)',
              hintText: 'e.g. Star Health / Infosys',
              prefixIcon: Icons.business_outlined,
            ),
          ),
        ],
      ),
    );
  }
}

class _MapProcedureSheet extends StatefulWidget {
  const _MapProcedureSheet({required this.api, required this.proc});
  final ApiServices api;
  final Map<String, dynamic> proc;

  @override
  State<_MapProcedureSheet> createState() => _MapProcedureSheetState();
}

class _MapProcedureSheetState extends State<_MapProcedureSheet> {
  late final TextEditingController _cdtCtrl;
  late final TextEditingController _icdCtrl;
  late final TextEditingController _snoCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _cdtCtrl = TextEditingController(text: '${widget.proc['cdt_code'] ?? ''}');
    _icdCtrl = TextEditingController(
      text: '${widget.proc['icd10_code'] ?? ''}',
    );
    _snoCtrl = TextEditingController(
      text: '${widget.proc['snodent_code'] ?? ''}',
    );
  }

  @override
  void dispose() {
    _cdtCtrl.dispose();
    _icdCtrl.dispose();
    _snoCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final res = await widget.api.post(
        '${ApiEndpoints.codingFeeBooks}/map-procedure',
        data: {
          'procedure_id': widget.proc['id'],
          'cdt_code': _cdtCtrl.text.trim().toUpperCase(),
          'icd10_code': _icdCtrl.text.trim().toUpperCase(),
          'snodent_code': _snoCtrl.text.trim().toUpperCase(),
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        if (mounted) Navigator.pop(context, true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fieldStyle = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500);

    return HospitalFormSheetScaffold(
      title: 'Map Clinical Codes',
      subtitle: '${widget.proc['treatment_procedure'] ?? 'Procedure'}',
      icon: Icons.link_rounded,
      submitLabel: 'Save Mapping',
      isSubmitting: _saving,
      onSubmit: _save,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const HospitalFormSectionHeader(
            title: 'Standard Terminologies',
            icon: Icons.code_rounded,
            topPadding: 0,
          ),
          TextField(
            controller: _cdtCtrl,
            style: fieldStyle,
            decoration: hospitalFormDecoration(
              context,
              labelText: 'CDT Code',
              hintText: 'e.g. D3330',
              prefixIcon: Icons.medical_services_outlined,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _icdCtrl,
            style: fieldStyle,
            decoration: hospitalFormDecoration(
              context,
              labelText: 'ICD-10 Code',
              hintText: 'e.g. K04.0',
              prefixIcon: Icons.assignment_outlined,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _snoCtrl,
            style: fieldStyle,
            decoration: hospitalFormDecoration(
              context,
              labelText: 'SNODENT Code',
              hintText: 'Optional SNODENT identifier',
              prefixIcon: Icons.tag_rounded,
            ),
          ),
        ],
      ),
    );
  }
}
