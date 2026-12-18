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
      useSafeArea: true,
      builder: (_) => _MapProcedureSheet(api: _api, proc: proc),
    );
    if (saved == true && mounted) unawaited(_loadOverview());
  }

  Future<void> _openCreateBookSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CreateFeeBookSheet(api: _api),
    );
    if (saved == true && mounted) unawaited(_loadOverview());
  }

  @override
  Widget build(BuildContext context) {
    final sym = _auth.currencySymbol;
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
    final canEdit = _auth.isSuperAdmin || _auth.isAdmin || _auth.isStaff;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Coding & Fee Books'),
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
              onPressed: _openCreateBookSheet,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New Fee Book'),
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText: 'Search D2391, K02.9, Extraction...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          isDense: true,
                          suffixIcon: _search.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _search = '');
                                    _loadOverview();
                                  },
                                )
                              : null,
                        ),
                        onSubmitted: (v) {
                          setState(() => _search = v);
                          _loadOverview();
                        },
                      ),
                    ),
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: ['ALL', 'CDT', 'ICD-10', 'SNODENT']
                            .map(
                              (sys) {
                                final selected = _systemFilter == sys;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(sys),
                                    selected: selected,
                                    showCheckmark: false,
                                    backgroundColor: cardColor,
                                    selectedColor: scheme.primary.withValues(
                                      alpha: 0.14,
                                    ),
                                    side: BorderSide(
                                      color: selected
                                          ? scheme.primary
                                          : borderColor,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    onSelected: (_) {
                                      HapticUtils.selection();
                                      setState(() => _systemFilter = sys);
                                      _loadOverview();
                                    },
                                  ),
                                );
                              },
                            )
                            .toList(),
                      ),
                    ),
                    Expanded(
                      child: _codes.isEmpty
                          ? const HospitalEmptyState(
                              icon: Icons.menu_book_outlined,
                              title: 'No matching clinical codes',
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 84),
                              itemCount: _codes.length,
                              itemBuilder: (_, idx) {
                                final c = _codes[idx];
                                final fee =
                                    double.tryParse(
                                      '${c['default_fee'] ?? 0}',
                                    ) ??
                                    0;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Material(
                                    color: cardColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: BorderSide(color: borderColor),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: ListTile(
                                      leading: Container(
                                        width: 42,
                                        height: 42,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: scheme.primary.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                        ),
                                        child: Text(
                                          '${c['code_system'] ?? 'CDT'}'
                                              .substring(0, 3),
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: scheme.primary,
                                          ),
                                        ),
                                      ),
                                      title: Text(
                                        '${c['code']} · ${c['title']}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${c['category'] ?? ''} • SAC ${c['gst_sac'] ?? '999312'} • ${(c['gst_exempt'] == true || c['gst_exempt'] == 1) ? 'Exempt 0%' : 'Taxable'}',
                                      ),
                                      trailing: fee > 0
                                          ? Text(
                                              '$sym${fee.round()}',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                color: scheme.primary,
                                              ),
                                            )
                                          : null,
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),

                // Tab 1: Multi-Tier Fee Books
                if (_feeBooks.isEmpty)
                  const HospitalEmptyState(
                    icon: Icons.layers_outlined,
                    title: 'No fee books configured yet',
                  )
                else
                  ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                    itemCount: _feeBooks.length,
                    itemBuilder: (_, idx) {
                      final b = _feeBooks[idx];
                      final items = (b['items'] is List)
                          ? (b['items'] as List).whereType<Map>().toList()
                          : const <Map>[];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: ExpansionTile(
                          shape: const Border(),
                          collapsedShape: const Border(),
                          title: Text(
                            '${b['name'] ?? 'Schedule'}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${(b['tier_type'] ?? 'standard').toString().toUpperCase()} • ${b['discount_pct'] ?? 0}% tier discount • ${items.length} overrides',
                          ),
                          children: items.isEmpty
                              ? [
                                  const Padding(
                                    padding: EdgeInsets.all(14),
                                    child: Text(
                                      'Base tariff rules apply automatically.',
                                    ),
                                  ),
                                ]
                              : items
                                    .map(
                                      (it) => ListTile(
                                        dense: true,
                                        title: Text('${it['item_name'] ?? ''}'),
                                        subtitle: Text(
                                          'Code: ${it['code'] ?? '—'}',
                                        ),
                                        trailing: Text(
                                          '$sym${it['fee'] ?? 0}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                        ),
                      );
                    },
                  ),

                // Tab 2: Procedure Coding Map
                if (_procedures.isEmpty)
                  const HospitalEmptyState(
                    icon: Icons.link_outlined,
                    title: 'No treatment procedures found',
                  )
                else
                  ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                    itemCount: _procedures.length,
                    itemBuilder: (_, idx) {
                      final p = _procedures[idx];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: borderColor),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            title: Text(
                              '${p['treatment_procedure'] ?? 'Procedure'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              'CDT: ${p['cdt_code'] ?? '—'} • ICD-10: ${p['icd10_code'] ?? '—'} • SNODENT: ${p['snodent_code'] ?? '—'}',
                            ),
                            trailing: canEdit
                                ? IconButton(
                                    icon: Icon(
                                      Icons.edit_rounded,
                                      color: scheme.primary,
                                    ),
                                    onPressed: () {
                                      HapticUtils.light();
                                      _openMapProcedureSheet(p);
                                    },
                                  )
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'New Multi-Tier Fee Book',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Fee Book Name *'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _tierType,
            decoration: const InputDecoration(labelText: 'Tier Type'),
            items: const [
              DropdownMenuItem(value: 'standard', child: Text('Standard')),
              DropdownMenuItem(value: 'branch', child: Text('Branch')),
              DropdownMenuItem(value: 'insurance', child: Text('Insurance')),
              DropdownMenuItem(value: 'corporate', child: Text('Corporate')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _tierType = v);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _discCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Tier Discount %'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _payerCtrl,
            decoration: const InputDecoration(
              labelText: 'Corporate / Insurance Payer (Optional)',
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Create Fee Book'),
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Map Codes: ${widget.proc['treatment_procedure'] ?? ''}',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _cdtCtrl,
            decoration: const InputDecoration(
              labelText: 'CDT Code (e.g. D3330)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _icdCtrl,
            decoration: const InputDecoration(
              labelText: 'ICD-10 Code (e.g. K04.0)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _snoCtrl,
            decoration: const InputDecoration(labelText: 'SNODENT Code'),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save Code Mapping'),
          ),
        ],
      ),
    );
  }
}
