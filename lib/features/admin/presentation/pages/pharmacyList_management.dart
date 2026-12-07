import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/pharmacy/data/api/pharmacy_api_service.dart';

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

  @override
  Widget build(BuildContext context) {
    final filtered = _items.where((m) {
      final name = (m['name'] ?? '').toString().toLowerCase();
      final cat = (m['category_name'] ?? '').toString().toLowerCase();
      final q = _search.toLowerCase();
      return q.isEmpty || name.contains(q) || cat.contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('All Medicines List'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () =>
                AddPharmacyHelper.addPharmacySheet(context, onSaved: _loadData),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search medicines by name or category...',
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
                ? const Center(child: Text('No medicines found'))
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final item = Map<String, dynamic>.from(
                          filtered[idx] as Map,
                        );
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(14),
                            leading: CircleAvatar(
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withValues(alpha: 0.12),
                              child: Icon(
                                Icons.medication,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            title: Text(
                              (item['name'] ?? '').toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              'Category: ${item['category_name'] ?? 'General'} • ₹${item['price'] ?? '0'}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit),
                                  onPressed: () =>
                                      AddPharmacyHelper.addPharmacySheet(
                                        context,
                                        itemData: item,
                                        onSaved: _loadData,
                                      ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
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
