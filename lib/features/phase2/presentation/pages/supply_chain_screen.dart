import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadOverview();
  }

  @override
  void dispose() {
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
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add Central Warehouse',
                style: Theme.of(ctx).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Warehouse Name *',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: codeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Code (e.g. WH-01)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: locCtrl,
                decoration: const InputDecoration(
                  labelText: 'City / Hub Address',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (nameCtrl.text.trim().isEmpty) return;
                        setModalState(() => saving = true);
                        try {
                          final res = await _api.post(
                            ApiEndpoints.supplyChainWarehouses,
                            data: {
                              'name': nameCtrl.text.trim(),
                              'code': codeCtrl.text.trim(),
                              'location': locCtrl.text.trim(),
                            },
                          );
                          if (res.data is Map && res.data['status'] == true) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            HapticUtils.medium();
                            unawaited(_loadOverview());
                          }
                        } finally {
                          if (ctx.mounted) setModalState(() => saving = false);
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Create Warehouse'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAddBatchSheet() async {
    var scope = 'inventory';
    final nameCtrl = TextEditingController();
    final batchCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '20');
    final costCtrl = TextEditingController(text: '0');
    final supplierCtrl = TextEditingController();
    var expiryDate = DateTime.now().add(const Duration(days: 180));
    var warehouseId = _warehouses.isNotEmpty
        ? int.tryParse('${_warehouses.first['id']}')
        : null;
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Receive Batch Stock (FEFO)',
                  style: Theme.of(ctx).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'inventory',
                      label: Text('Consumable'),
                    ),
                    ButtonSegment(value: 'pharmacy', label: Text('Medicine')),
                  ],
                  selected: {scope},
                  onSelectionChanged: (s) =>
                      setModalState(() => scope = s.first),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Item Name *'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: batchCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Batch / Lot # *',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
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
                        controller: costCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Unit Cost (${_auth.currencySymbol})',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: supplierCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Supplier',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_warehouses.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: warehouseId,
                    decoration: const InputDecoration(
                      labelText: 'Target Warehouse (Optional)',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        child: Text('Direct to Active Branch'),
                      ),
                      ..._warehouses.map(
                        (w) => DropdownMenuItem<int?>(
                          value: int.tryParse('${w['id']}'),
                          child: Text((w['name'] ?? 'Warehouse').toString()),
                        ),
                      ),
                    ],
                    onChanged: (v) => setModalState(() => warehouseId = v),
                  ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: expiryDate,
                      firstDate: DateTime.now().subtract(
                        const Duration(days: 30),
                      ),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (d != null) setModalState(() => expiryDate = d);
                  },
                  icon: const Icon(Icons.event_rounded, size: 16),
                  label: Text(
                    'Expiry: ${DateFormat('dd MMM yyyy').format(expiryDate)}',
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (nameCtrl.text.trim().isEmpty ||
                              batchCtrl.text.trim().isEmpty) {
                            return;
                          }
                          setModalState(() => saving = true);
                          try {
                            final res = await _api.post(
                              ApiEndpoints.supplyChainBatches,
                              data: {
                                'item_scope': scope,
                                'item_name': nameCtrl.text.trim(),
                                'batch_number': batchCtrl.text.trim(),
                                'qty_received': int.tryParse(qtyCtrl.text) ?? 1,
                                'unit_cost':
                                    double.tryParse(costCtrl.text) ?? 0,
                                'expiry_date': DateFormat('yyyy-MM-dd')
                                    .format(expiryDate),
                                'supplier_name': supplierCtrl.text.trim(),
                                if (warehouseId != null)
                                  'warehouse_id': warehouseId,
                              },
                            );
                            if (res.data is Map && res.data['status'] == true) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              HapticUtils.medium();
                              unawaited(_loadOverview());
                            }
                          } finally {
                            if (ctx.mounted)
                              setModalState(() => saving = false);
                          }
                        },
                  child: Text(saving ? 'Receiving...' : 'Receive Batch'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openCreateTransferSheet() async {
    var warehouseId = _warehouses.isNotEmpty
        ? int.tryParse('${_warehouses.first['id']}')
        : null;
    var targetBranchId = _branches.isNotEmpty
        ? int.tryParse('${_branches.first['id']}')
        : null;
    final itemCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '10');
    var scope = 'inventory';
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'New Stock Transfer Requisition',
                style: Theme.of(ctx).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              if (_warehouses.isNotEmpty)
                DropdownButtonFormField<int>(
                  initialValue: warehouseId,
                  decoration: const InputDecoration(
                    labelText: 'Source Warehouse',
                  ),
                  items: _warehouses
                      .map(
                        (w) => DropdownMenuItem<int>(
                          value: int.tryParse('${w['id']}'),
                          child: Text((w['name'] ?? 'Warehouse').toString()),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setModalState(() => warehouseId = v),
                ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: targetBranchId,
                decoration: const InputDecoration(labelText: 'Target Branch *'),
                items: _branches
                    .map(
                      (b) => DropdownMenuItem<int>(
                        value: int.tryParse('${b['id']}'),
                        child: Text((b['name'] ?? 'Branch').toString()),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setModalState(() => targetBranchId = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: itemCtrl,
                decoration: const InputDecoration(labelText: 'Item Name *'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: scope,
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
                      onChanged: (v) =>
                          setModalState(() => scope = v ?? 'inventory'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Qty *'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (targetBranchId == null ||
                            itemCtrl.text.trim().isEmpty) {
                          return;
                        }
                        setModalState(() => saving = true);
                        try {
                          final res = await _api.post(
                            ApiEndpoints.supplyChainRequisitions,
                            data: {
                              'source_type': warehouseId != null
                                  ? 'warehouse'
                                  : 'branch',
                              if (warehouseId != null)
                                'warehouse_id': warehouseId
                              else
                                'source_hospital_id':
                                    _auth.activeHospitalId ?? targetBranchId,
                              'target_hospital_id': targetBranchId,
                              'item_scope': scope,
                              'items': [
                                {
                                  'item_name': itemCtrl.text.trim(),
                                  'qty_requested':
                                      int.tryParse(qtyCtrl.text) ?? 1,
                                },
                              ],
                            },
                          );
                          if (res.data is Map && res.data['status'] == true) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            HapticUtils.medium();
                            unawaited(_loadOverview());
                          }
                        } finally {
                          if (ctx.mounted) setModalState(() => saving = false);
                        }
                      },
                child: Text(saving ? 'Creating...' : 'Create Requisition'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _dispenseFefo(Map<String, dynamic> batch) async {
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
  }

  Future<void> _transitionReq(int id, String nextStatus) async {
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
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Supply Chain & FEFO'),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadOverview,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'FEFO (${_batches.length})'),
            Tab(text: 'Transfers (${_requisitions.length})'),
            Tab(text: 'Warehouses (${_warehouses.length})'),
          ],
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text(
                          'Expiring (${_summary['expiring_soon'] ?? 0})',
                        ),
                        selected: _alertFilter == 'expiring',
                        onSelected: (v) {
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
                        onSelected: (v) {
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
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: st == 'expired'
                                      ? AppTheme.errorColor.withValues(
                                          alpha: 0.15,
                                        )
                                      : Colors.blue.withValues(alpha: 0.12),
                                  child: const Icon(Icons.qr_code_2_rounded),
                                ),
                                title: Text(
                                  (b['item_name'] ?? 'Item').toString(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  'Batch: ${b['batch_number'] ?? '-'} • Exp: ${b['expiry_date'] ?? '-'}\nAvail: ${b['qty_available'] ?? 0}/${b['qty_received'] ?? 0} • ${b['hospital_name'] ?? b['warehouse_name'] ?? 'Central'}',
                                ),
                                isThreeLine: true,
                                trailing:
                                    st == 'active' &&
                                        (int.tryParse(
                                                  '${b['qty_available'] ?? 0}',
                                                ) ??
                                                0) >
                                            0
                                    ? IconButton(
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                        ),
                                        tooltip: 'Dispense 1 (FEFO)',
                                        onPressed: () => _dispenseFefo(b),
                                      )
                                    : HospitalStatusBadge(label: st),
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
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            (r['requisition_no'] ??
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
                                      '${r['source_label'] ?? 'Warehouse'} → ${r['target_hospital_name'] ?? 'Branch'}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    if (next != null) ...[
                                      const SizedBox(height: 8),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: FilledButton.tonal(
                                          onPressed: () => _transitionReq(
                                            int.parse('${r['id']}'),
                                            next,
                                          ),
                                          child: Text(
                                            'Mark ${next.toUpperCase()}',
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
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: const CircleAvatar(
                                  child: Icon(Icons.warehouse_rounded),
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
