import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/pharmacy/data/api/pharmacy_api_service.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';

class PharmacylistManagement extends StatefulWidget {
  const PharmacylistManagement({super.key});

  @override
  State<PharmacylistManagement> createState() => _PharmacylistManagementState();
}

class _PharmacylistManagementState extends State<PharmacylistManagement> {
  late final PharmacyApiService _api;
  List<dynamic> _items = [];
  bool _loading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _api = PharmacyApiService(Get.find<ApiServices>());
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final data = await _api.getPharmacyList();
      if (mounted) setState(() => _items = data);
    } catch (e) {
      Get.snackbar('Error', e.toString(), snackPosition: SnackPosition.BOTTOM);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openDetail(Map<String, dynamic> item) {
    final isActive = item['status'] != 0;
    HospitalDetailSheet.show(
      context,
      title: (item['name'] ?? 'Medicine').toString(),
      subtitle: (item['category_name'] ?? 'General Pharmacy').toString(),
      badge: isActive ? 'Active' : 'Inactive',
      icon: Icons.local_pharmacy_rounded,
      fields: [
        HospitalDetailField(
          label: 'Unit Price',
          value: '₹${item['price'] ?? 0}',
          icon: Icons.payments_outlined,
        ),
        HospitalDetailField(
          label: 'Available Stock',
          value: (item['available_stock'] ?? item['stock'] ?? 'N/A').toString(),
          icon: Icons.inventory_2_outlined,
        ),
        HospitalDetailField(
          label: 'Category',
          value: (item['category_name'] ?? 'General').toString(),
          icon: Icons.category_outlined,
        ),
      ],
      actions: [
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            AddPharmacyHelper.addPharmacySheet(
              context,
              itemData: item,
              onSaved: _loadData,
            );
          },
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('Edit Medicine'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _items.where((m) {
      final name = (m['name'] ?? '').toString().toLowerCase();
      final cat = (m['category_name'] ?? '').toString().toLowerCase();
      final q = _search.toLowerCase();
      return q.isEmpty || name.contains(q) || cat.contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('All Medicines List'),
        actions: [
          const HospitalThemeAction(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadData,
          ),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () =>
                AddPharmacyHelper.addPharmacySheet(context, onSaved: _loadData),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: HospitalSearchField(
              hintText: 'Search medicines by name or category...',
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? const HospitalEmptyState(
                    icon: Icons.medication_outlined,
                    title: 'No medicines found',
                  )
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final item = Map<String, dynamic>.from(
                          filtered[idx] as Map,
                        );
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            onTap: () => _openDetail(item),
                            contentPadding: const EdgeInsets.all(14),
                            leading: CircleAvatar(
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withValues(alpha: 0.12),
                              child: Icon(
                                Icons.medication_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            title: Text(
                              (item['name'] ?? '').toString(),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            subtitle: Text(
                              'Category: ${item['category_name'] ?? 'General'} • ₹${item['price'] ?? '0'}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_rounded),
                                  onPressed: () =>
                                      AddPharmacyHelper.addPharmacySheet(
                                        context,
                                        itemData: item,
                                        onSaved: _loadData,
                                      ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  onPressed: () async {
                                    final id =
                                        int.tryParse(item['id'].toString()) ??
                                        0;
                                    if (id > 0) {
                                      await _api.deletePharmacyItem(id);
                                      await _loadData();
                                    }
                                  },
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

class AddPharmacyHelper {
  static Future<void> addPharmacySheet(
    BuildContext context, {
    Map<String, dynamic>? itemData,
    VoidCallback? onSaved,
  }) async {
    final api = PharmacyApiService(Get.find<ApiServices>());
    final categories = await api.getPharmacyCategories();
    if (!context.mounted) return;

    final nameController = TextEditingController(
      text: (itemData?['name'] ?? '').toString(),
    );
    final priceController = TextEditingController(
      text: (itemData?['price'] ?? '').toString(),
    );
    int selectedCategoryId =
        int.tryParse(itemData?['category_id']?.toString() ?? '') ??
        (categories.isNotEmpty
            ? (int.tryParse(categories.first['id'].toString()) ?? 1)
            : 1);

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
                        itemData != null ? 'Update Medicine' : 'Add Medicine',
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
                              child: Text(
                                (c['name'] ?? c['category_name'] ?? 'Category')
                                    .toString(),
                              ),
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
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Medicine Name *',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Price *'),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        try {
                          final payload = <String, dynamic>{
                            if (itemData != null) 'id': itemData['id'],
                            'category_id': selectedCategoryId,
                            'name': nameController.text.trim(),
                            'price': priceController.text.trim(),
                          };
                          if (itemData != null) {
                            await api.updatePharmacyItem(payload);
                          } else {
                            await api.addPharmacyItem(payload);
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          onSaved?.call();
                          Get.snackbar(
                            'Success',
                            itemData != null
                                ? 'Medicine updated'
                                : 'Medicine added',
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
