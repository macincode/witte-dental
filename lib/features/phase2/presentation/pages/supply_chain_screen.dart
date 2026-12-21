import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class SupplyChainScreen extends StatefulWidget {
  const SupplyChainScreen({super.key});

  @override
  State<SupplyChainScreen> createState() => _SupplyChainScreenState();
}

class _SupplyChainScreenState extends State<SupplyChainScreen>
    with SingleTickerProviderStateMixin {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  late TabController _tabController;

  bool _loading = true;
  String _alertFilter = '';
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _warehouses = [];
  List<Map<String, dynamic>> _branches = [];
  List<Map<String, dynamic>> _batches = [];
  List<Map<String, dynamic>> _requisitions = [];
  List<Map<String, dynamic>> _inventoryItems = [];
  List<Map<String, dynamic>> _pharmacyItems = [];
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
    super.dispose();
  }

  Future<void> _loadOverview() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get(
        ApiEndpoints.supplyChainOverview,
        queryParameters: {if (_alertFilter.isNotEmpty) 'alert': _alertFilter},
      );
      final body = res.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final d = body['data'] as Map;
        if (mounted) {
          setState(() {
            _summary = Map<String, dynamic>.from(
              (d['summary'] as Map?) ?? const {},
            );
            _warehouses = ((d['warehouses'] as List?) ?? const [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList();
            _branches = ((d['branches'] as List?) ?? const [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList();
            _batches = ((d['batches'] as List?) ?? const [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList();
            _requisitions = ((d['requisitions'] as List?) ?? const [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList();
            _inventoryItems = ((d['inventory_items'] as List?) ?? const [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList();
            _pharmacyItems = ((d['pharmacy_items'] as List?) ?? const [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList();
          });
        }
      }
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'Supply Chain',
          'Unable to load FEFO batches and transfers.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreateWarehouseSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _WarehouseSheet(api: _api),
    );
    if (saved == true && mounted) unawaited(_loadOverview());
  }

  Future<void> _openAddBatchSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _BatchSheet(
        api: _api,
        currencySymbol: _auth.currencySymbol,
        warehouses: _warehouses,
        inventoryItems: _inventoryItems,
        pharmacyItems: _pharmacyItems,
      ),
    );
    if (saved == true && mounted) unawaited(_loadOverview());
  }

  Future<void> _openCreateTransferSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TransferSheet(
        api: _api,
        activeHospitalId: _auth.activeHospitalId,
        warehouses: _warehouses,
        branches: _branches,
        inventoryItems: _inventoryItems,
        pharmacyItems: _pharmacyItems,
      ),
    );
    if (saved == true && mounted) unawaited(_loadOverview());
  }

  Future<void> _dispenseFefo(Map<String, dynamic> batch) async {
    try {
      final res = await _api.post(
        ApiEndpoints.supplyChainDispense,
        data: {
          'item_scope': batch['item_scope'] ?? 'inventory',
          'item_name': batch['item_name'],
          if (batch['inventory_id'] != null)
            'inventory_id': batch['inventory_id'],
          if (batch['pharmacy_subcategory_id'] != null)
            'pharmacy_subcategory_id': batch['pharmacy_subcategory_id'],
          'quantity': 1,
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        Get.snackbar('FEFO Dispensed', '1 unit dispensed from earliest batch.');
        unawaited(_loadOverview());
      } else {
        Get.snackbar(
          'Dispense Failed',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Unable to dispense'}',
        );
      }
    } catch (_) {
      Get.snackbar(
        'Dispense Failed',
        'Network or server error while dispensing.',
      );
    }
  }

  Future<void> _transitionReq(int id, String nextStatus) async {
    try {
      final res = await _api.put(
        '${ApiEndpoints.supplyChainRequisitions}/$id/transition',
        data: {'status': nextStatus},
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        unawaited(_loadOverview());
      } else {
        Get.snackbar(
          'Error',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Transition failed'}',
        );
      }
    } catch (_) {
      Get.snackbar('Error', 'Unable to update transfer requisition.');
    }
  }

  @override
  Widget build(BuildContext context) {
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
              'Supply Chain & FEFO',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Batch expiry alerts & branch transfers',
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
                tabs: [
                  Tab(text: 'FEFO (${_batches.length})'),
                  Tab(text: 'Transfers (${_requisitions.length})'),
                  Tab(text: 'Warehouses (${_warehouses.length})'),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tabController.index == 1) {
            _openCreateTransferSheet();
          } else if (_tabController.index == 2) {
            _openCreateWarehouseSheet();
          } else {
            _openAddBatchSheet();
          }
        },
        icon: const Icon(Icons.add_rounded),
        label: AnimatedBuilder(
          animation: _tabController,
          builder: (_, __) => Text(
            _tabController.index == 1
                ? 'Transfer'
                : _tabController.index == 2
                ? 'Warehouse'
                : 'Add Batch',
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text(
                          'Expiring (${_summary['expiring_soon_30d'] ?? 0})',
                        ),
                        selected: _alertFilter == 'expiring',
                        showCheckmark: false,
                        backgroundColor: cardColor,
                        selectedColor: AppTheme.warningColor.withValues(
                          alpha: 0.14,
                        ),
                        side: BorderSide(
                          color: _alertFilter == 'expiring'
                              ? AppTheme.warningColor
                              : borderColor,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        onSelected: (v) {
                          HapticUtils.selection();
                          setState(() => _alertFilter = v ? 'expiring' : '');
                          _loadOverview();
                        },
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(
                          'Expired (${_summary['expired_batches'] ?? 0})',
                        ),
                        selected: _alertFilter == 'expired',
                        showCheckmark: false,
                        backgroundColor: cardColor,
                        selectedColor: AppTheme.errorColor.withValues(
                          alpha: 0.14,
                        ),
                        side: BorderSide(
                          color: _alertFilter == 'expired'
                              ? AppTheme.errorColor
                              : borderColor,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        onSelected: (v) {
                          HapticUtils.selection();
                          setState(() => _alertFilter = v ? 'expired' : '');
                          _loadOverview();
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      if (_batches.isEmpty)
                        const HospitalEmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'No FEFO batches match filter',
                        )
                      else
                        ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 84),
                          itemCount: _batches.length,
                          itemBuilder: (_, idx) {
                            final b = _batches[idx];
                            final st = (b['status'] ?? 'active').toString();
                            final rem =
                                int.tryParse('${b['qty_remaining'] ?? 0}') ?? 0;
                            final recd =
                                int.tryParse('${b['qty_received'] ?? 0}') ?? 0;
                            final badgeColor = st == 'expired'
                                ? AppTheme.errorColor
                                : scheme.primary;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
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
                                    decoration: BoxDecoration(
                                      color: badgeColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.qr_code_2_rounded,
                                      color: badgeColor,
                                      size: 20,
                                    ),
                                  ),
                                  title: Text(
                                    (b['item_name'] ?? 'Item').toString(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Batch: ${b['batch_number'] ?? '-'} • Exp: ${b['expiry_date'] ?? '-'}\nRem: $rem/$recd • ${b['hospital_name'] ?? b['warehouse_name'] ?? 'Central'}',
                                  ),
                                  isThreeLine: true,
                                  trailing: st == 'active' && rem > 0
                                      ? IconButton(
                                          icon: Icon(
                                            Icons.remove_circle_outline,
                                            color: scheme.primary,
                                          ),
                                          tooltip: 'Dispense 1 (FEFO)',
                                          onPressed: () {
                                            HapticUtils.light();
                                            _dispenseFefo(b);
                                          },
                                        )
                                      : HospitalStatusBadge(
                                          label: st,
                                          color: badgeColor,
                                        ),
                                ),
                              ),
                            );
                          },
                        ),
                      if (_requisitions.isEmpty)
                        const HospitalEmptyState(
                          icon: Icons.local_shipping_outlined,
                          title: 'No transfer requisitions yet',
                        )
                      else
                        ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 84),
                          itemCount: _requisitions.length,
                          itemBuilder: (_, idx) {
                            final r = _requisitions[idx];
                            final st = (r['status'] ?? 'requested').toString();
                            final next = switch (st) {
                              'requested' => 'approved',
                              'approved' => 'dispatched',
                              'dispatched' => 'received',
                              _ => null,
                            };
                            final src =
                                (r['warehouse_name'] ??
                                        r['source_hospital_name'] ??
                                        'Central')
                                    .toString();
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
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
                                          (r['transfer_code'] ??
                                                  'REQ-${r['id']}')
                                              .toString(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      HospitalStatusBadge(label: st),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '$src → ${r['target_hospital_name'] ?? 'Branch'}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  if (next != null ||
                                      st == 'requested' ||
                                      st == 'approved') ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        if (st == 'requested' ||
                                            st == 'approved')
                                          TextButton(
                                            onPressed: () => _transitionReq(
                                              int.parse('${r['id']}'),
                                              'cancelled',
                                            ),
                                            child: const Text('Cancel'),
                                          ),
                                        if (next != null)
                                          FilledButton.tonal(
                                            style: FilledButton.styleFrom(
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            onPressed: () => _transitionReq(
                                              int.parse('${r['id']}'),
                                              next,
                                            ),
                                            child: Text(
                                              'Mark ${next.toUpperCase()}',
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                      if (_warehouses.isEmpty)
                        const HospitalEmptyState(
                          icon: Icons.warehouse_outlined,
                          title: 'No central warehouses configured',
                        )
                      else
                        ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 84),
                          itemCount: _warehouses.length,
                          itemBuilder: (_, idx) {
                            final w = _warehouses[idx];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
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
                                    decoration: BoxDecoration(
                                      color: scheme.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.warehouse_rounded,
                                      color: scheme.primary,
                                      size: 20,
                                    ),
                                  ),
                                  title: Text(
                                    (w['name'] ?? 'Warehouse').toString(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Code: ${w['code'] ?? '-'} • ${w['location'] ?? 'Central Hub'}',
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _WarehouseSheet extends StatefulWidget {
  const _WarehouseSheet({required this.api});
  final ApiServices api;

  @override
  State<_WarehouseSheet> createState() => _WarehouseSheetState();
}

class _WarehouseSheetState extends State<_WarehouseSheet> {
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _locCtrl = TextEditingController();
  var _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _locCtrl.dispose();
    super.dispose();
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
            'Add Central Warehouse',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Warehouse Name *'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _codeCtrl,
            decoration: const InputDecoration(labelText: 'Code (e.g. WH-01)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _locCtrl,
            decoration: const InputDecoration(labelText: 'City / Hub Address'),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving
                ? null
                : () async {
                    if (_nameCtrl.text.trim().isEmpty) return;
                    setState(() => _saving = true);
                    try {
                      final res = await widget.api.post(
                        ApiEndpoints.supplyChainWarehouses,
                        data: {
                          'name': _nameCtrl.text.trim(),
                          'code': _codeCtrl.text.trim(),
                          'location': _locCtrl.text.trim(),
                        },
                      );
                      if (res.data is Map && res.data['status'] == true) {
                        if (context.mounted) Navigator.pop(context, true);
                        HapticUtils.medium();
                      } else {
                        Get.snackbar(
                          'Error',
                          '${(res.data is Map ? res.data['message'] : null) ?? 'Save failed'}',
                        );
                      }
                    } catch (_) {
                      Get.snackbar('Error', 'Could not save warehouse.');
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
            child: Text(_saving ? 'Saving...' : 'Create Warehouse'),
          ),
        ],
      ),
    );
  }
}

class _BatchSheet extends StatefulWidget {
  const _BatchSheet({
    required this.api,
    required this.currencySymbol,
    required this.warehouses,
    required this.inventoryItems,
    required this.pharmacyItems,
  });

  final ApiServices api;
  final String currencySymbol;
  final List<Map<String, dynamic>> warehouses;
  final List<Map<String, dynamic>> inventoryItems;
  final List<Map<String, dynamic>> pharmacyItems;

  @override
  State<_BatchSheet> createState() => _BatchSheetState();
}

class _BatchSheetState extends State<_BatchSheet> {
  final _nameCtrl = TextEditingController();
  final _batchCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '20');
  final _costCtrl = TextEditingController(text: '0');
  final _supplierCtrl = TextEditingController();

  var _scope = 'inventory';
  int? _catalogId;
  int? _warehouseId;
  var _expiryDate = DateTime.now().add(const Duration(days: 180));
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _warehouseId = widget.warehouses.isNotEmpty
        ? int.tryParse('${widget.warehouses.first['id']}')
        : null;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _batchCtrl.dispose();
    _qtyCtrl.dispose();
    _costCtrl.dispose();
    _supplierCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _scope == 'pharmacy'
        ? widget.pharmacyItems
        : widget.inventoryItems;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Receive Batch Stock (FEFO)',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'inventory', label: Text('Consumable')),
                ButtonSegment(value: 'pharmacy', label: Text('Medicine')),
              ],
              selected: {_scope},
              onSelectionChanged: (s) => setState(() {
                _scope = s.first;
                _catalogId = null;
              }),
            ),
            if (items.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int?>(
                initialValue: _catalogId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Catalog Item (Syncs Stock)',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    child: Text('-- Custom / Enter Below --'),
                  ),
                  ...items.map((it) {
                    final label = _scope == 'pharmacy'
                        ? (it['sub_name'] ?? it['name'] ?? 'Medicine')
                              .toString()
                        : (it['material_name'] ?? 'Item').toString();
                    return DropdownMenuItem<int?>(
                      value: int.tryParse('${it['id']}'),
                      child: Text(label, overflow: TextOverflow.ellipsis),
                    );
                  }),
                ],
                onChanged: (v) {
                  final match = items.firstWhereOrNull(
                    (it) => int.tryParse('${it['id']}') == v,
                  );
                  setState(() {
                    _catalogId = v;
                    if (match != null) {
                      _nameCtrl.text =
                          (_scope == 'pharmacy'
                                  ? (match['sub_name'] ?? match['name'])
                                  : match['material_name'])
                              .toString();
                    }
                  });
                },
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Item Name *'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _batchCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Batch / Lot # *',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Qty *'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _costCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Unit Cost (${widget.currencySymbol})',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _supplierCtrl,
                    decoration: const InputDecoration(labelText: 'Supplier'),
                  ),
                ),
              ],
            ),
            if (widget.warehouses.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int?>(
                initialValue: _warehouseId,
                decoration: const InputDecoration(
                  labelText: 'Target Warehouse (Optional)',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    child: Text('Direct to Active Branch'),
                  ),
                  ...widget.warehouses.map(
                    (w) => DropdownMenuItem<int?>(
                      value: int.tryParse('${w['id']}'),
                      child: Text((w['name'] ?? 'Warehouse').toString()),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _warehouseId = v),
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _expiryDate,
                  firstDate: DateTime.now().subtract(const Duration(days: 30)),
                  lastDate: DateTime.now().add(const Duration(days: 3650)),
                );
                if (d != null && mounted) setState(() => _expiryDate = d);
              },
              icon: const Icon(Icons.event_rounded, size: 16),
              label: Text(
                'Expiry: ${DateFormat('dd MMM yyyy').format(_expiryDate)}',
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving
                  ? null
                  : () async {
                      if (_nameCtrl.text.trim().isEmpty ||
                          _batchCtrl.text.trim().isEmpty) {
                        Get.snackbar(
                          'Validation',
                          'Item name and batch number are required.',
                        );
                        return;
                      }
                      setState(() => _saving = true);
                      try {
                        final res = await widget.api.post(
                          ApiEndpoints.supplyChainBatches,
                          data: {
                            'item_scope': _scope,
                            if (_scope == 'inventory' && _catalogId != null)
                              'inventory_id': _catalogId,
                            if (_scope == 'pharmacy' && _catalogId != null)
                              'pharmacy_subcategory_id': _catalogId,
                            'item_name': _nameCtrl.text.trim(),
                            'batch_number': _batchCtrl.text.trim(),
                            'qty_received': int.tryParse(_qtyCtrl.text) ?? 1,
                            'unit_cost': double.tryParse(_costCtrl.text) ?? 0,
                            'expiry_date': DateFormat('yyyy-MM-dd')
                                .format(_expiryDate),
                            'supplier_name': _supplierCtrl.text.trim(),
                            if (_warehouseId != null)
                              'warehouse_id': _warehouseId,
                          },
                        );
                        if (res.data is Map && res.data['status'] == true) {
                          if (context.mounted) Navigator.pop(context, true);
                          HapticUtils.medium();
                        } else {
                          Get.snackbar(
                            'Error',
                            '${(res.data is Map ? res.data['message'] : null) ?? 'Could not receive batch'}',
                          );
                        }
                      } catch (_) {
                        Get.snackbar('Error', 'Unable to save batch.');
                      } finally {
                        if (mounted) setState(() => _saving = false);
                      }
                    },
              child: Text(_saving ? 'Receiving...' : 'Receive Batch'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransferSheet extends StatefulWidget {
  const _TransferSheet({
    required this.api,
    required this.activeHospitalId,
    required this.warehouses,
    required this.branches,
    required this.inventoryItems,
    required this.pharmacyItems,
  });

  final ApiServices api;
  final int? activeHospitalId;
  final List<Map<String, dynamic>> warehouses;
  final List<Map<String, dynamic>> branches;
  final List<Map<String, dynamic>> inventoryItems;
  final List<Map<String, dynamic>> pharmacyItems;

  @override
  State<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<_TransferSheet> {
  final _itemCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '10');

  int? _warehouseId;
  int? _targetBranchId;
  int? _catalogId;
  var _scope = 'inventory';
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _warehouseId = widget.warehouses.isNotEmpty
        ? int.tryParse('${widget.warehouses.first['id']}')
        : null;
    _targetBranchId = widget.branches.isNotEmpty
        ? int.tryParse('${widget.branches.first['id']}')
        : widget.activeHospitalId;
  }

  @override
  void dispose() {
    _itemCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = _scope == 'pharmacy'
        ? widget.pharmacyItems
        : widget.inventoryItems;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'New Stock Transfer Requisition',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (widget.warehouses.isNotEmpty) ...[
              DropdownButtonFormField<int?>(
                initialValue: _warehouseId,
                decoration: const InputDecoration(
                  labelText: 'Source Warehouse',
                ),
                items: widget.warehouses
                    .map(
                      (w) => DropdownMenuItem<int?>(
                        value: int.tryParse('${w['id']}'),
                        child: Text((w['name'] ?? 'Warehouse').toString()),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _warehouseId = v),
              ),
              const SizedBox(height: 10),
            ],
            DropdownButtonFormField<int>(
              initialValue: _targetBranchId,
              decoration: const InputDecoration(labelText: 'Target Branch *'),
              items: widget.branches
                  .map(
                    (b) => DropdownMenuItem<int>(
                      value: int.tryParse('${b['id']}'),
                      child: Text((b['name'] ?? 'Branch').toString()),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _targetBranchId = v),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _scope,
                    decoration: const InputDecoration(labelText: 'Scope'),
                    items: const [
                      DropdownMenuItem(
                        value: 'inventory',
                        child: Text('Inventory'),
                      ),
                      DropdownMenuItem(
                        value: 'pharmacy',
                        child: Text('Pharmacy'),
                      ),
                    ],
                    onChanged: (v) => setState(() {
                      _scope = v ?? 'inventory';
                      _catalogId = null;
                    }),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Qty *'),
                  ),
                ),
              ],
            ),
            if (catalog.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int?>(
                initialValue: _catalogId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Catalog Item (Syncs Stock)',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    child: Text('-- Enter Below --'),
                  ),
                  ...catalog.map((it) {
                    final label = _scope == 'pharmacy'
                        ? (it['sub_name'] ?? it['name'] ?? 'Medicine')
                              .toString()
                        : (it['material_name'] ?? 'Item').toString();
                    return DropdownMenuItem<int?>(
                      value: int.tryParse('${it['id']}'),
                      child: Text(label, overflow: TextOverflow.ellipsis),
                    );
                  }),
                ],
                onChanged: (v) {
                  final match = catalog.firstWhereOrNull(
                    (it) => int.tryParse('${it['id']}') == v,
                  );
                  setState(() {
                    _catalogId = v;
                    if (match != null) {
                      _itemCtrl.text =
                          (_scope == 'pharmacy'
                                  ? (match['sub_name'] ?? match['name'])
                                  : match['material_name'])
                              .toString();
                    }
                  });
                },
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _itemCtrl,
              decoration: const InputDecoration(labelText: 'Item Name *'),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving
                  ? null
                  : () async {
                      if (_targetBranchId == null ||
                          _itemCtrl.text.trim().isEmpty) {
                        Get.snackbar(
                          'Validation',
                          'Target branch and item name are required.',
                        );
                        return;
                      }
                      setState(() => _saving = true);
                      try {
                        final res = await widget.api.post(
                          ApiEndpoints.supplyChainRequisitions,
                          data: {
                            'source_type': _warehouseId != null
                                ? 'warehouse'
                                : 'branch',
                            if (_warehouseId != null)
                              'warehouse_id': _warehouseId
                            else
                              'source_hospital_id':
                                  widget.activeHospitalId ?? _targetBranchId,
                            'target_hospital_id': _targetBranchId,
                            'item_scope': _scope,
                            'items': [
                              {
                                'item_name': _itemCtrl.text.trim(),
                                if (_scope == 'inventory' && _catalogId != null)
                                  'inventory_id': _catalogId,
                                if (_scope == 'pharmacy' && _catalogId != null)
                                  'pharmacy_subcategory_id': _catalogId,
                                'qty_requested':
                                    int.tryParse(_qtyCtrl.text) ?? 1,
                              },
                            ],
                          },
                        );
                        if (res.data is Map && res.data['status'] == true) {
                          if (context.mounted) Navigator.pop(context, true);
                          HapticUtils.medium();
                        } else {
                          Get.snackbar(
                            'Error',
                            '${(res.data is Map ? res.data['message'] : null) ?? 'Could not create requisition'}',
                          );
                        }
                      } catch (_) {
                        Get.snackbar('Error', 'Unable to submit requisition.');
                      } finally {
                        if (mounted) setState(() => _saving = false);
                      }
                    },
              child: Text(_saving ? 'Creating...' : 'Create Requisition'),
            ),
          ],
        ),
      ),
    );
  }
}
