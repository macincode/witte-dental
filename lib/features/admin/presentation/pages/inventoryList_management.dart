import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/inventory/data/api/inventory_api_service.dart';

class InventorylistManagement extends StatefulWidget {
  const InventorylistManagement({super.key});

  @override
  State<InventorylistManagement> createState() =>
      _InventorylistManagementState();
}

class _InventorylistManagementState extends State<InventorylistManagement> {
  late final InventoryApiService _api;
  List<dynamic> _items = [];
  List<dynamic> _categories = [];
  bool _loading = true;
  String _search = '';
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    _api = InventoryApiService(Get.find<ApiServices>());
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _api.getInventoryList(),
        _api.getInventoryCategories(),
      ]);
      if (mounted) {
        setState(() {
          _items = results[0];
          _categories = results[1];
        });
      }
    } catch (e) {
      Get.snackbar('Error', e.toString(), snackPosition: SnackPosition.BOTTOM);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoryNames = <String>[
      'All',
      ..._categories
          .map((c) => c['name']?.toString() ?? '')
          .where((s) => s.isNotEmpty),
    ];

    final filtered = _items.where((item) {
      final name = (item['material_name'] ?? '').toString().toLowerCase();
      final make = (item['make'] ?? '').toString().toLowerCase();
      final cat = (item['category_name'] ?? '').toString();
      final matchesSearch =
          _search.isEmpty ||
          name.contains(_search.toLowerCase()) ||
          make.contains(_search.toLowerCase());
      final matchesCat = _selectedCategory == 'All' || cat == _selectedCategory;
      return matchesSearch && matchesCat;
    }).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Inventory List'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => AddInventoryHelper.addInventorySheet(
              context,
              onSaved: _loadData,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
              itemCount: categoryNames.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final c = categoryNames[idx];
                return ChoiceChip(
                  label: Text(c),
                  selected: _selectedCategory == c,
                  onSelected: (_) => setState(() => _selectedCategory = c),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search material name or make...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? const Center(child: Text('No inventory items found'))
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final item = Map<String, dynamic>.from(
                          filtered[idx] as Map,
                        );
                        final avail =
                            int.tryParse(
                              item['stock_available']?.toString() ?? '',
                            ) ??
                            0;
                        final stockColor = avail <= 0
                            ? Colors.red
                            : (avail <= 10 ? Colors.orange : Colors.green);

                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        (item['material_name'] ?? '')
                                            .toString(),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    Chip(
                                      label: Text(
                                        'Avail: $avail',
                                        style: TextStyle(
                                          color: stockColor,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      backgroundColor: stockColor.withValues(
                                        alpha: 0.12,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  'Category: ${item['category_name'] ?? 'Uncategorized'} • Make: ${item['make'] ?? 'N/A'}',
                                  style: TextStyle(color: Colors.grey[600]),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Stock In: ${item['stock_in'] ?? 0}  •  Stock Out: ${item['stock_out'] ?? 0}  •  Condition: ${item['condition_status'] ?? 'Good'}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () =>
                                            AddInventoryHelper.addInventorySheet(
                                              context,
                                              itemData: item,
                                              onSaved: _loadData,
                                            ),
                                        icon: const Icon(Icons.edit, size: 16),
                                        label: const Text('Update Stock'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.red,
                                        ),
                                        onPressed: () async {
                                          final id =
                                              int.tryParse(
                                                item['id'].toString(),
                                              ) ??
                                              0;
                                          if (id > 0) {
                                            await _api.deleteInventoryItem(id);
                                            await _loadData();
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.delete,
                                          size: 16,
                                        ),
                                        label: const Text('Delete'),
                                      ),
                                    ),
                                  ],
                                ),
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
    );
  }
}

class AddInventoryHelper {
  static Future<void> addInventorySheet(
    BuildContext context, {
    Map<String, dynamic>? itemData,
    VoidCallback? onSaved,
  }) async {
    final api = InventoryApiService(Get.find<ApiServices>());
    final categories = await api.getInventoryCategories();
    if (!context.mounted) return;

    final materialController = TextEditingController(
      text: (itemData?['material_name'] ?? '').toString(),
    );
    final makeController = TextEditingController(
      text: (itemData?['make'] ?? '').toString(),
    );
    final stockInController = TextEditingController(
      text: (itemData?['stock_in'] ?? '0').toString(),
    );
    final stockOutController = TextEditingController(
      text: (itemData?['stock_out'] ?? '0').toString(),
    );
    int selectedCategoryId =
        int.tryParse(itemData?['category_id']?.toString() ?? '') ??
        (categories.isNotEmpty
            ? (int.tryParse(categories.first['id'].toString()) ?? 1)
            : 1);
    String condition = (itemData?['condition_status'] ?? 'Good').toString();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(ctx).colorScheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        itemData != null
                            ? 'Update Inventory Item'
                            : 'Add Inventory Item',
                        style: Theme.of(ctx).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (categories.isNotEmpty)
                    DropdownButtonFormField<int>(
                      initialValue: selectedCategoryId,
                      decoration: const InputDecoration(
                        labelText: 'Category *',
                      ),
                      items: categories
                          .map(
                            (c) => DropdownMenuItem<int>(
                              value: int.tryParse(c['id'].toString()) ?? 1,
                              child: Text(c['name'].toString()),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setModalState(() => selectedCategoryId = v);
                        }
                      },
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: materialController,
                    decoration: const InputDecoration(
                      labelText: 'Material Name *',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: makeController,
                    decoration: const InputDecoration(
                      labelText: 'Make / Brand',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: stockInController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Stock In (>= 0) *',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: stockOutController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Stock Out (>= 0)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue:
                        ['Good', 'Fair', 'Damaged'].contains(condition)
                        ? condition
                        : 'Good',
                    decoration: const InputDecoration(labelText: 'Condition'),
                    items: const ['Good', 'Fair', 'Damaged']
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => condition = v);
                    },
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        final stockIn =
                            int.tryParse(stockInController.text.trim()) ?? -1;
                        final stockOut =
                            int.tryParse(stockOutController.text.trim()) ?? 0;
                        if (stockIn < 0 || stockOut < 0) {
                          Get.snackbar(
                            'Validation',
                            'Stock quantities must be 0 or greater.',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                          return;
                        }
                        try {
                          final payload = <String, dynamic>{
                            if (itemData != null) 'id': itemData['id'],
                            'category_id': selectedCategoryId,
                            'material_name': materialController.text.trim(),
                            'make': makeController.text.trim(),
                            'stock_in': stockIn,
                            'stock_out': stockOut,
                            'condition_status': condition,
                          };
                          if (itemData != null) {
                            await api.updateInventoryItem(payload);
                          } else {
                            await api.addInventoryItem(payload);
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          onSaved?.call();
                          Get.snackbar(
                            'Success',
                            itemData != null
                                ? 'Inventory updated'
                                : 'Inventory item added',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        } catch (e) {
                          Get.snackbar(
                            'Error',
                            e.toString().replaceFirst('Exception: ', ''),
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        }
                      },
                      child: Text(itemData != null ? 'Update' : 'Submit'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
