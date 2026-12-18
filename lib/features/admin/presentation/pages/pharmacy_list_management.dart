import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/pharmacy/data/api/pharmacy_api_service.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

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
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('All Medicines List'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
        actions: [
          // Preserved Refresh action for reuse:
          // AppBarActionButton(
          //   icon: Icons.refresh_rounded,
          //   tooltip: 'Refresh',
          //   onPressed: () {
          //     HapticUtils.light();
          //     _loadData();
          //   },
          // ),
          // const SizedBox(width: 8),
          AppBarActionButton(
            icon: Icons.add_rounded,
            tooltip: 'Add Medicine',
            isAccent: true,
            onPressed: () {
              HapticUtils.light();
              AddPharmacyHelper.addPharmacySheet(context, onSaved: _loadData);
            },
          ),
          const SizedBox(width: 12),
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
                              onTap: () {
                                HapticUtils.light();
                                _openDetail(item);
                              },
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              leading: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.medication_rounded,
                                  color: scheme.primary,
                                  size: 21,
                                ),
                              ),
                              title: Text(
                                (item['sub_name'] ?? item['name'] ?? '')
                                    .toString(),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  'Category: ${item['category_name'] ?? 'General'} • ₹${item['price'] ?? '0'} • Stock: ${item['available_stock'] ?? item['stock'] ?? 0}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit',
                                    icon: Icon(
                                      Icons.edit_rounded,
                                      color: scheme.primary,
                                    ),
                                    onPressed: () {
                                      HapticUtils.light();
                                      AddPharmacyHelper.addPharmacySheet(
                                        context,
                                        itemData: item,
                                        onSaved: _loadData,
                                      );
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Delete',
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      color: scheme.error,
                                    ),
                                    onPressed: () async {
                                      HapticUtils.medium();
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

    final mutableCategories = List<dynamic>.from(categories);
    final nameController = TextEditingController(
      text: (itemData?['sub_name'] ?? itemData?['name'] ?? '').toString(),
    );
    final priceController = TextEditingController(
      text: (itemData?['price'] ?? '').toString(),
    );
    final stockController = TextEditingController(
      text: (itemData?['available_stock'] ?? itemData?['stock'] ?? '0')
          .toString(),
    );
    final descController = TextEditingController(
      text: (itemData?['description'] ?? '').toString(),
    );

    int? resolveSelectedCat() {
      if (mutableCategories.isEmpty) return null;
      final preferred = int.tryParse(
        (itemData?['prescription_category_id'] ??
                itemData?['category_id'] ??
                '')
            .toString(),
      );
      final validIds = mutableCategories
          .map((c) => int.tryParse(c['id']?.toString() ?? ''))
          .whereType<int>()
          .toList();
      if (validIds.isEmpty) return null;
      return preferred != null && validIds.contains(preferred)
          ? preferred
          : validIds.first;
    }

    var selectedCategoryId = resolveSelectedCat();
    var submitting = false;

    final hostTheme = Theme.of(context);
    final pureDark =
        hostTheme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final sheetColor = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : hostTheme.colorScheme.surface;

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
              color: sheetColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: pureDark
                  ? const Border(
                      top: BorderSide(color: AppTheme.pureDarkBorderColor),
                    )
                  : null,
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: mutableCategories.isNotEmpty
                            ? DropdownButtonFormField<int>(
                                initialValue: selectedCategoryId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Category *',
                                ),
                                items: mutableCategories
                                    .map(
                                      (c) => DropdownMenuItem<int>(
                                        value:
                                            int.tryParse(c['id'].toString()) ??
                                            0,
                                        child: Text(
                                          (c['name'] ??
                                                  c['category_name'] ??
                                                  'Category')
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
                              )
                            : const InputDecorator(
                                decoration: InputDecoration(
                                  labelText: 'Category *',
                                ),
                                child: Text('No category yet — add one'),
                              ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Add Category',
                        icon: const Icon(Icons.create_new_folder_outlined),
                        onPressed: () async {
                          final catCtrl = TextEditingController();
                          final created = await showDialog<String>(
                            context: ctx,
                            builder: (dCtx) => AlertDialog(
                              title: const Text('New Pharmacy Category'),
                              content: TextField(
                                controller: catCtrl,
                                autofocus: true,
                                decoration: const InputDecoration(
                                  labelText: 'Category Name *',
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dCtx),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(dCtx, catCtrl.text.trim()),
                                  child: const Text('Create'),
                                ),
                              ],
                            ),
                          );
                          if (created == null || created.isEmpty) return;
                          try {
                            await api.addPharmacyCategory(created, '');
                            final refreshed = await api.getPharmacyCategories();
                            setModalState(() {
                              mutableCategories
                                ..clear()
                                ..addAll(refreshed);
                              if (mutableCategories.isNotEmpty) {
                                selectedCategoryId = int.tryParse(
                                  mutableCategories.last['id'].toString(),
                                );
                              }
                            });
                          } catch (e) {
                            Get.snackbar(
                              'Error',
                              e.toString().replaceFirst('Exception: ', ''),
                              snackPosition: SnackPosition.BOTTOM,
                            );
                          }
                        },
                      ),
                    ],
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
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Price *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: stockController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Stock Quantity *',
                      hintText: 'Available units in stock',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descController,
                    decoration: const InputDecoration(
                      labelText: 'Description / Notes',
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              if (selectedCategoryId == null) {
                                Get.snackbar(
                                  'Validation',
                                  'Please create or select a pharmacy category first.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                                return;
                              }
                              final medName = nameController.text.trim();
                              final priceVal = double.tryParse(
                                priceController.text.trim(),
                              );
                              final stockVal = int.tryParse(
                                stockController.text.trim(),
                              );
                              if (medName.isEmpty) {
                                Get.snackbar(
                                  'Validation',
                                  'Medicine name is required.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                                return;
                              }
                              if (priceVal == null || priceVal < 0) {
                                Get.snackbar(
                                  'Validation',
                                  'Please enter a valid non-negative price.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                                return;
                              }
                              if (stockVal == null || stockVal < 0) {
                                Get.snackbar(
                                  'Validation',
                                  'Please enter a valid Stock Quantity.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                                return;
                              }
                              setModalState(() => submitting = true);
                              try {
                                final payload = <String, dynamic>{
                                  if (itemData != null) 'id': itemData['id'],
                                  'category_id': selectedCategoryId,
                                  'sub_name': medName,
                                  'name': medName,
                                  'price': priceController.text.trim(),
                                  'available_stock': stockVal,
                                  'description': descController.text.trim(),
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
                                if (ctx.mounted) {
                                  setModalState(() => submitting = false);
                                }
                                Get.snackbar(
                                  'Error',
                                  e.toString().replaceFirst('Exception: ', ''),
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                              }
                            },
                      child: submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(itemData != null ? 'Update' : 'Submit'),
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
