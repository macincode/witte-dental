import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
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
  final TextEditingController _searchCtrl = TextEditingController();
  String _search = '';
  String _filter = 'all';

  Future<void> _refresh() => _auth.loadAdminDashboard();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchCtrl.clear();
    setState(() {
      _search = '';
      _filter = 'all';
    });
  }

  Future<void> _openBranch(_BranchItem branch) async {
    HapticUtils.light();
    final isAlreadyActive = _auth.activeHospitalId == branch.id;
    if (!isAlreadyActive) {
      final switched = await _auth.switchHospital(branch.toSwitchPayload());
      if (!switched) return;
    }
    await Get.to(
      () => HospitalDashboardScreen(
        hospitalId: branch.id,
        hospitalName: branch.name,
      ),
    );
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
    final appBarColor = pureDark
        ? AppTheme.pureDarkBackgroundColor
        : scheme.surface;
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : isDark
        ? AppTheme.darkThemeSurfaceColor
        : AppTheme.lightThemeSurfaceColor;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Scaffold(
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        backgroundColor: appBarColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Hospital Branches'),
            Text(
              'Multi-branch clinic switcher & analytics',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontSize: 11.5,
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
        // Preserved Refresh action for reuse (with theme_aware_app_bar import):
        // actions: [
        //   AppBarActionButton(
        //     icon: Icons.refresh_rounded,
        //     tooltip: 'Refresh',
        //     onPressed: () {
        //       HapticUtils.light();
        //       _refresh();
        //     },
        //   ),
        //   const SizedBox(width: 12),
        // ],
      ),
      body: Obx(() {
        final adminDashboard = _auth.adminDashboard;
        final dashboardHospitals = adminDashboard?.data.hospitals ?? [];
        final rawList = dashboardHospitals.isNotEmpty
            ? dashboardHospitals
            : _auth.availableHospitals;

        final allBranches = rawList.map(_BranchItem.fromDynamic).toList();
        final activeBranch = allBranches.cast<_BranchItem?>().firstWhere(
          (b) => b != null && b.id == _auth.activeHospitalId,
          orElse: () => null,
        );
        final mainCount = allBranches.where((b) => b.isMain).length;
        final subBranchCount = allBranches.length - mainCount;

        final hospitals = allBranches.where((branch) {
          if (_filter == 'main' && !branch.isMain) return false;
          if (_filter == 'branch' && branch.isMain) return false;
          if (_search.trim().isEmpty) return true;
          final q = _search.trim().toLowerCase();
          return branch.name.toLowerCase().contains(q) ||
              branch.code.toLowerCase().contains(q) ||
              branch.location.toLowerCase().contains(q) ||
              branch.phone.toLowerCase().contains(q);
        }).toList();

        return RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (activeBranch != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: _ActiveBranchBanner(
                      branch: activeBranch,
                      totalCount: allBranches.length,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      pureDark: pureDark,
                      isDark: isDark,
                      onOpenDashboard: () => _openBranch(activeBranch),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: HospitalSearchField(
                              controller: _searchCtrl,
                              hintText: 'Search branch, code, or city...',
                              onChanged: (v) => setState(() => _search = v),
                            ),
                          ),
                          if (_search.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            IconButton.filledTonal(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _search = '');
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _BranchFilterPill(
                              label: 'All Clinics',
                              count: allBranches.length,
                              selected: _filter == 'all',
                              cardColor: cardColor,
                              borderColor: borderColor,
                              onTap: () => setState(() => _filter = 'all'),
                            ),
                            const SizedBox(width: 8),
                            _BranchFilterPill(
                              label: 'Main',
                              count: mainCount,
                              selected: _filter == 'main',
                              cardColor: cardColor,
                              borderColor: borderColor,
                              onTap: () => setState(() => _filter = 'main'),
                            ),
                            const SizedBox(width: 8),
                            _BranchFilterPill(
                              label: 'Branches',
                              count: subBranchCount,
                              selected: _filter == 'branch',
                              cardColor: cardColor,
                              borderColor: borderColor,
                              onTap: () => setState(() => _filter = 'branch'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_auth.isLoading && hospitals.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (hospitals.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: HospitalEmptyState(
                    icon: Icons.domain_disabled_rounded,
                    title: 'No hospital branches found',
                    subtitle: _search.isNotEmpty || _filter != 'all'
                        ? 'Try clearing your search or clinic filter.'
                        : 'No branches are currently assigned to your account.',
                    action: (_search.isNotEmpty || _filter != 'all')
                        ? OutlinedButton.icon(
                            onPressed: _clearFilters,
                            icon: const Icon(
                              Icons.filter_alt_off_rounded,
                              size: 16,
                            ),
                            label: const Text('Clear Filters'),
                          )
                        : null,
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  sliver: SliverList.separated(
                    itemCount: hospitals.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final branch = hospitals[index];
                      final isActiveBranch =
                          _auth.activeHospitalId == branch.id;
                      return _BranchDirectoryCard(
                        branch: branch,
                        isActiveBranch: isActiveBranch,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        isDark: isDark,
                        pureDark: pureDark,
                        onTap: () => _openBranch(branch),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}

class _BranchItem {
  const _BranchItem({
    required this.id,
    required this.name,
    required this.code,
    required this.location,
    required this.phone,
    required this.status,
    required this.isMain,
    this.rawMap,
  });

  factory _BranchItem.fromDynamic(dynamic raw) {
    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      final addr = map['address'];
      final location = addr is Map
          ? [
              addr['city'],
              addr['state'],
            ].where((e) => e != null && '$e'.trim().isNotEmpty).join(', ')
          : (addr ?? '').toString().trim();
      return _BranchItem(
        id: int.tryParse(map['id']?.toString() ?? '') ?? 0,
        name: (map['name'] ?? 'Hospital').toString(),
        code: (map['code'] ?? '').toString(),
        location: location,
        phone: (map['phone'] ?? '').toString(),
        status: (map['status'] ?? 'active').toString(),
        isMain: map['is_main'] == true || map['is_main'] == 1,
        rawMap: map,
      );
    }

    final dyn = raw as dynamic;
    var location = '';
    try {
      final addr = dyn.address;
      if (addr is Map) {
        location = [
          addr['city'],
          addr['state'],
        ].where((e) => e != null && '$e'.trim().isNotEmpty).join(', ');
      }
    } catch (_) {}

    var phone = '';
    try {
      phone = (dyn.phone ?? '').toString();
    } catch (_) {}

    var status = 'active';
    try {
      final rawStatus = (dyn.status ?? '').toString().trim();
      if (rawStatus.isNotEmpty) status = rawStatus;
    } catch (_) {}

    return _BranchItem(
      id: int.tryParse(dyn.id.toString()) ?? 0,
      name: dyn.name.toString(),
      code: (dyn.code ?? '').toString(),
      location: location,
      phone: phone,
      status: status,
      isMain: dyn.isMain == true,
    );
  }

  final int id;
  final String name;
  final String code;
  final String location;
  final String phone;
  final String status;
  final bool isMain;
  final Map<String, dynamic>? rawMap;

  Map<String, dynamic> toSwitchPayload() {
    if (rawMap != null) return rawMap!;
    return {'id': id, 'name': name, 'code': code, 'is_main': isMain};
  }
}

class _ActiveBranchBanner extends StatelessWidget {
  const _ActiveBranchBanner({
    required this.branch,
    required this.totalCount,
    required this.cardColor,
    required this.borderColor,
    required this.pureDark,
    required this.isDark,
    required this.onOpenDashboard,
  });

  final _BranchItem branch;
  final int totalCount;
  final Color cardColor;
  final Color borderColor;
  final bool pureDark;
  final bool isDark;
  final VoidCallback onOpenDashboard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = scheme.primary;
    final containerBg = pureDark
        ? cardColor
        : isDark
        ? Color.alphaBlend(accent.withValues(alpha: 0.14), cardColor)
        : Color.alphaBlend(accent.withValues(alpha: 0.06), cardColor);

    return Material(
      color: containerBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: accent.withValues(alpha: pureDark ? 0.5 : 0.35),
          width: 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenDashboard,
        child: Padding(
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
                      color: AppTheme.successColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: AppTheme.successColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'CURRENT WORKSPACE',
                          style: TextStyle(
                            color: AppTheme.successColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$totalCount Clinics',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.local_hospital_rounded,
                      color: accent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Active: ${branch.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (branch.code.isNotEmpty) branch.code,
                            if (branch.location.isNotEmpty) branch.location,
                          ].join(' • '),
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
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Open',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BranchFilterPill extends StatelessWidget {
  const _BranchFilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.cardColor,
    required this.borderColor,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final Color cardColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: selected ? scheme.primary : cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: selected ? scheme.primary : borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: selected ? Colors.white : scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.22)
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BranchDirectoryCard extends StatelessWidget {
  const _BranchDirectoryCard({
    required this.branch,
    required this.isActiveBranch,
    required this.cardColor,
    required this.borderColor,
    required this.isDark,
    required this.pureDark,
    required this.onTap,
  });

  final _BranchItem branch;
  final bool isActiveBranch;
  final Color cardColor;
  final Color borderColor;
  final bool isDark;
  final bool pureDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = branch.isMain ? scheme.primary : scheme.secondary;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isActiveBranch
              ? scheme.primary.withValues(alpha: 0.65)
              : borderColor,
          width: isActiveBranch ? 1.5 : 1,
        ),
        boxShadow: isDark || pureDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    branch.isMain
                        ? Icons.local_hospital_rounded
                        : Icons.apartment_rounded,
                    color: accent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            branch.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (branch.isMain)
                            const HospitalStatusBadge(label: 'MAIN'),
                          if (isActiveBranch)
                            const HospitalStatusBadge(label: 'ACTIVE'),
                        ],
                      ),
                      const SizedBox(height: 5),
                      if (branch.code.isNotEmpty ||
                          branch.location.isNotEmpty ||
                          branch.phone.isNotEmpty)
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (branch.code.isNotEmpty)
                              _MetaTextChip(
                                icon: Icons.qr_code_2_rounded,
                                label: branch.code,
                              ),
                            if (branch.location.isNotEmpty)
                              _MetaTextChip(
                                icon: Icons.location_on_outlined,
                                label: branch.location,
                              ),
                            if (branch.phone.isNotEmpty)
                              _MetaTextChip(
                                icon: Icons.call_outlined,
                                label: branch.phone,
                              ),
                          ],
                        )
                      else
                        Text(
                          isActiveBranch
                              ? 'Active branch • Tap to view analytics'
                              : 'Tap to switch & view analytics',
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
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaTextChip extends StatelessWidget {
  const _MetaTextChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: scheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
