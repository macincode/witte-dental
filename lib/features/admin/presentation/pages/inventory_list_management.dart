import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/inventory/data/api/inventory_api_service.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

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

  String _stockLabel(int avail) {
    if (avail <= 0) return 'Out of Stock';
    if (avail <= 10) return 'Low Stock';
    return 'In Stock';
  }

  void _openDetail(Map<String, dynamic> item, int avail) {
    HospitalDetailSheet.show(
      context,
      title: (item['material_name'] ?? 'Supply Item').toString(),
      subtitle: (item['category_name'] ?? 'Uncategorized').toString(),
      badge: _stockLabel(avail),
      icon: Icons.inventory_2_rounded,
      fields: [
        HospitalDetailField(
          label: 'Make / Brand',
          value: (item['make'] ?? 'N/A').toString(),
          icon: Icons.precision_manufacturing_outlined,
        ),
        HospitalDetailField(
          label: 'Available Quantity',
          value: '$avail units',
          icon: Icons.inventory_rounded,
        ),
        HospitalDetailField(
          label: 'Stock In / Stock Out',
          value:
              'In: ${item['stock_in'] ?? 0}  •  Out: ${item['stock_out'] ?? 0}',
          icon: Icons.swap_vert_rounded,
        ),
        HospitalDetailField(
          label: 'Condition Status',
          value: (item['condition_status'] ?? 'Good').toString(),
          icon: Icons.verified_outlined,
        ),
      ],
      actions: [
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            AddInventoryHelper.addInventorySheet(
              context,
              itemData: item,
              onSaved: _loadData,
            );
          },
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('Update Stock'),
        ),
      ],
    );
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
        title: const Text('Inventory List'),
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
            tooltip: 'Add Item',
            isAccent: true,
            onPressed: () {
              HapticUtils.light();
              AddInventoryHelper.addInventorySheet(context, onSaved: _loadData);
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: HospitalSearchField(
              hintText: 'Search material name or make...',
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: categoryNames.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final c = categoryNames[idx];
                final selected = _selectedCategory == c;
                return ChoiceChip(
                  label: Text(c),
                  selected: selected,
                  showCheckmark: false,
                  backgroundColor: cardColor,
                  selectedColor: scheme.primary.withValues(alpha: 0.14),
                  side: BorderSide(
                    color: selected ? scheme.primary : borderColor,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  onSelected: (_) {
                    HapticUtils.selection();
                    setState(() => _selectedCategory = c);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? const HospitalEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No inventory items found',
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
                        final avail =
                            int.tryParse(
                              item['stock_available']?.toString() ?? '',
                            ) ??
                            0;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: borderColor),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                HapticUtils.light();
                                _openDetail(item, avail);
                              },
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
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        HospitalStatusBadge(
                                          label: 'Avail: $avail',
                                          color: avail <= 0
                                              ? AppTheme.errorColor
                                              : (avail <= 10
                                                    ? AppTheme.warningColor
                                                    : AppTheme.successColor),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Category: ${item['category_name'] ?? 'Uncategorized'} • Make: ${item['make'] ?? 'N/A'}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Stock In: ${item['stock_in'] ?? 0}  •  Stock Out: ${item['stock_out'] ?? 0}  •  Condition: ${item['condition_status'] ?? 'Good'}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: FilledButton.tonalIcon(
                                            style: FilledButton.styleFrom(
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            onPressed: () {
                                              HapticUtils.light();
                                              AddInventoryHelper.addInventorySheet(
                                                context,
                                                itemData: item,
                                                onSaved: _loadData,
                                              );
                                            },
                                            icon: const Icon(
                                              Icons.edit_rounded,
                                              size: 16,
                                            ),
                                            label: const Text('Update Stock'),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: scheme.error,
                                              side: BorderSide(
                                                color: scheme.error.withValues(
                                                  alpha: 0.35,
                                                ),
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            onPressed: () async {
                                              HapticUtils.medium();
                                              final id =
                                                  int.tryParse(
                                                    item['id'].toString(),
                                                  ) ??
                                                  0;
                                              if (id > 0) {
                                                await _api.deleteInventoryItem(
                                                  id,
                                                );
                                                await _loadData();
                                              }
                                            },
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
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

    final mutableCategories = List<dynamic>.from(categories);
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

    int? resolveSelectedCat() {
      if (mutableCategories.isEmpty) return null;
      final preferred = int.tryParse(
        itemData?['category_id']?.toString() ?? '',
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
    var condition = (itemData?['condition_status'] ?? 'Good').toString();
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
                                          (c['name'] ?? 'Category').toString(),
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
                              title: const Text('New Inventory Category'),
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
                            await api.addInventoryCategory(created);
                            final refreshed = await api
                                .getInventoryCategories();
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
                      onPressed: submitting
                          ? null
                          : () async {
                              if (selectedCategoryId == null) {
                                Get.snackbar(
                                  'Validation',
                                  'Please create or select an inventory category first.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                                return;
                              }
                              final materialName = materialController.text
                                  .trim();
                              if (materialName.isEmpty) {
                                Get.snackbar(
                                  'Validation',
                                  'Material name is required.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                                return;
                              }
                              final stockIn =
                                  int.tryParse(stockInController.text.trim()) ??
                                  -1;
                              final stockOut =
                                  int.tryParse(
                                    stockOutController.text.trim(),
                                  ) ??
                                  0;
                              if (stockIn < 0 || stockOut < 0) {
                                Get.snackbar(
                                  'Validation',
                                  'Stock quantities must be 0 or greater.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                                return;
                              }
                              setModalState(() => submitting = true);
                              try {
                                final payload = <String, dynamic>{
                                  if (itemData != null) 'id': itemData['id'],
                                  'category_id': selectedCategoryId,
                                  'material_name': materialName,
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
