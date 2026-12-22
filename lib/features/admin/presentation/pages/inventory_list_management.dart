import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final TextEditingController _searchController = TextEditingController();
  List<dynamic> _items = [];
  List<dynamic> _categories = [];
  bool _loading = true;
  String _search = '';
  String _selectedCategory = 'All';
  String _stockFilter = 'All';
  String _screenTitle = 'Inventory List';

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map) {
      if (args['title'] is String && (args['title'] as String).isNotEmpty) {
        _screenTitle = args['title'] as String;
      }
      if (args['stockFilter'] is String) {
        _stockFilter = args['stockFilter'] as String;
      }
    }
    _api = InventoryApiService(Get.find<ApiServices>());
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int _avail(dynamic item) =>
      int.tryParse(item['stock_available']?.toString() ?? '') ??
      ((int.tryParse(item['stock_in']?.toString() ?? '') ?? 0) -
          (int.tryParse(item['stock_out']?.toString() ?? '') ?? 0));

  bool _matchesStockFilter(int avail) {
    switch (_stockFilter) {
      case 'in':
        return avail > 10;
      case 'low':
        return avail > 0 && avail <= 10;
      case 'out':
        return avail <= 0;
      default:
        return true;
    }
  }

  String _stockFilterLabel(String key) {
    switch (key) {
      case 'in':
        return 'In Stock';
      case 'low':
        return 'Low Stock';
      case 'out':
        return 'Out of Stock';
      default:
        return 'All Stock';
    }
  }

  void _clearAllFilters() {
    _searchController.clear();
    setState(() {
      _search = '';
      _selectedCategory = 'All';
      _stockFilter = 'All';
    });
  }

  int _countForStock(String key) {
    final base = _items.where((item) {
      final cat = (item['category_name'] ?? '').toString().trim();
      return _selectedCategory == 'All' || cat == _selectedCategory;
    });
    if (key == 'All') return base.length;
    return base.where((item) {
      final avail = _avail(item);
      switch (key) {
        case 'in':
          return avail > 10;
        case 'low':
          return avail > 0 && avail <= 10;
        case 'out':
          return avail <= 0;
        default:
          return true;
      }
    }).length;
  }

  Future<void> _showStockFilterSheet() async {
    HapticUtils.selection();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final options = [
      ('All', 'All Stock Levels', Icons.inventory_2_outlined, scheme.primary),
      (
        'in',
        'In Stock (> 10 units)',
        Icons.check_circle_outline_rounded,
        AppTheme.successColor,
      ),
      (
        'low',
        'Low Stock (1–10 units)',
        Icons.warning_amber_rounded,
        AppTheme.warningColor,
      ),
      (
        'out',
        'Out of Stock (0 units)',
        Icons.remove_shopping_cart_outlined,
        AppTheme.errorColor,
      ),
    ];

    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DecoratedBox(
        decoration: BoxDecoration(
          color: pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: pureDark
              ? const Border(
                  top: BorderSide(color: AppTheme.pureDarkBorderColor),
                )
              : null,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(
                          alpha: isDark ? 0.18 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Icon(
                        Icons.tune_rounded,
                        color: scheme.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Filter by Stock Level',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Monitor supplies by stock availability',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_stockFilter != 'All')
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop('All'),
                        child: const Text('Reset'),
                      ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                thickness: 0.8,
                color: borderColor.withValues(alpha: 0.65),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                child: Column(
                  children: [
                    for (var i = 0; i < options.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      Builder(
                        builder: (_) {
                          final opt = options[i];
                          final isSelected = _stockFilter == opt.$1;
                          final tone = opt.$4;
                          final count = _countForStock(opt.$1);
                          return Material(
                            color: isSelected
                                ? tone.withValues(alpha: isDark ? 0.16 : 0.08)
                                : (pureDark
                                      ? AppTheme.pureDarkContainerHigh
                                      : scheme.surface),
                            borderRadius: BorderRadius.circular(14),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                HapticUtils.selection();
                                Navigator.of(ctx).pop(opt.$1);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected ? tone : borderColor,
                                    width: isSelected ? 1.4 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: tone.withValues(
                                          alpha: isDark ? 0.2 : 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        opt.$3,
                                        size: 18,
                                        color: isDark
                                            ? Color.lerp(
                                                tone,
                                                Colors.white,
                                                0.25,
                                              )
                                            : tone,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        opt.$2,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w600,
                                              color: isSelected
                                                  ? (isDark
                                                        ? Color.lerp(
                                                            tone,
                                                            Colors.white,
                                                            0.25,
                                                          )
                                                        : tone)
                                                  : scheme.onSurface,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? tone.withValues(alpha: 0.18)
                                            : (pureDark
                                                  ? AppTheme
                                                        .pureDarkBackgroundColor
                                                  : scheme
                                                        .surfaceContainerHighest),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        '$count',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: isSelected
                                                  ? tone
                                                  : scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      isSelected
                                          ? Icons.check_circle_rounded
                                          : Icons
                                                .radio_button_unchecked_rounded,
                                      size: 20,
                                      color: isSelected
                                          ? tone
                                          : scheme.onSurfaceVariant.withValues(
                                              alpha: 0.55,
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _stockFilter = picked);
    }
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
    final itemId = int.tryParse(item['id']?.toString() ?? '') ?? 0;
    final errorColor = Theme.of(context).colorScheme.error;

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
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: errorColor,
            side: BorderSide(color: errorColor.withValues(alpha: 0.4)),
          ),
          onPressed: () async {
            HapticUtils.medium();
            Navigator.of(context).pop();
            if (itemId > 0) {
              await _api.deleteInventoryItem(itemId);
              await _loadData();
            }
          },
          icon: const Icon(Icons.delete_outline_rounded, size: 18),
          label: const Text('Delete'),
        ),
        FilledButton.icon(
          onPressed: () {
            HapticUtils.light();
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
    int countForCategory(String cat) {
      final base = _items.where((i) => _matchesStockFilter(_avail(i))).toList();
      if (cat == 'All') return base.length;
      return base
          .where((i) => (i['category_name'] ?? '').toString().trim() == cat)
          .length;
    }

    final rawCategories = <String>{
      ..._categories
          .map((c) => (c['name'] ?? c['category_name'] ?? '').toString().trim())
          .where((s) => s.isNotEmpty),
      ..._items
          .map((i) => (i['category_name'] ?? '').toString().trim())
          .where((s) => s.isNotEmpty),
    }.toList();
    final populatedCats = rawCategories
        .where((c) => countForCategory(c) > 0)
        .toList();
    final emptyCats = rawCategories
        .where((c) => countForCategory(c) == 0)
        .toList();
    final categoryNames = <String>['All', ...populatedCats, ...emptyCats];

    final filtered = _items.where((item) {
      final name = (item['material_name'] ?? '').toString().toLowerCase();
      final make = (item['make'] ?? '').toString().toLowerCase();
      final cat = (item['category_name'] ?? '').toString().trim();
      final avail = _avail(item);
      final query = _search.toLowerCase();
      final matchesSearch =
          query.isEmpty ||
          name.contains(query) ||
          make.contains(query) ||
          cat.toLowerCase().contains(query);
      final matchesCat = _selectedCategory == 'All' || cat == _selectedCategory;
      final matchesStock = _matchesStockFilter(avail);
      return matchesSearch && matchesCat && matchesStock;
    }).toList();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final hasActiveFilters =
        _search.isNotEmpty ||
        _selectedCategory != 'All' ||
        _stockFilter != 'All';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _screenTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Stock Levels, Brands & Condition',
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            color: cardColor,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _search = v),
                        decoration: InputDecoration(
                          hintText: 'Search material name, brand, category...',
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
                                    _searchController.clear();
                                    setState(() => _search = '');
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: _stockFilter != 'All'
                          ? scheme.primary
                          : scheme.primary.withValues(
                              alpha: isDark ? 0.18 : 0.1,
                            ),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _showStockFilterSheet,
                        child: Container(
                          height: 44,
                          width: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _stockFilter != 'All'
                                  ? scheme.primary
                                  : scheme.primary.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Icon(
                            Icons.tune_rounded,
                            size: 20,
                            color: _stockFilter != 'All'
                                ? Colors.white
                                : scheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_stockFilter != 'All') ...[
                  const SizedBox(height: 8),
                  InputChip(
                    label: Text(
                      'Stock: ${_stockFilterLabel(_stockFilter)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    deleteIcon: const Icon(Icons.close_rounded, size: 15),
                    onDeleted: () => setState(() => _stockFilter = 'All'),
                  ),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(bottom: 4),
                    itemCount: categoryNames.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final c = categoryNames[idx];
                      final selected = _selectedCategory == c;
                      final chipInk = selected
                          ? (isDark
                                ? Color.lerp(
                                    scheme.primary,
                                    Colors.white,
                                    0.25,
                                  )!
                                : scheme.primary)
                          : scheme.onSurface;
                      return ChoiceChip(
                        avatar: Icon(
                          c == 'All'
                              ? Icons.inventory_2_outlined
                              : Icons.folder_outlined,
                          size: 15,
                          color: selected ? chipInk : scheme.onSurfaceVariant,
                        ),
                        label: Text(
                          '$c (${countForCategory(c)})',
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
                            : cardColor,
                        selectedColor: scheme.primary.withValues(
                          alpha: isDark ? 0.22 : 0.12,
                        ),
                        side: BorderSide(
                          color: selected ? scheme.primary : borderColor,
                          width: selected ? 1.3 : 1,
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
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.45),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 60),
                        HospitalEmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'No inventory items found',
                          subtitle: hasActiveFilters
                              ? 'Try clearing your search, category, or stock level filter.'
                              : 'Add consumables or equipment to start tracking stock.',
                          action: hasActiveFilters
                              ? OutlinedButton.icon(
                                  onPressed: _clearAllFilters,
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
                    onRefresh: _loadData,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final item = Map<String, dynamic>.from(
                          filtered[idx] as Map,
                        );
                        return _buildInventoryCard(
                          context,
                          item,
                          isDark: isDark,
                          pureDark: pureDark,
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildInventoryCard(
    BuildContext context,
    Map<String, dynamic> item, {
    required bool isDark,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final avail = _avail(item);
    final statusLabel = _stockLabel(avail);
    final statusTone = AppTheme.statusColor(statusLabel);
    final name = (item['material_name'] ?? 'Supply Item').toString().trim();
    final category = (item['category_name'] ?? 'Uncategorized')
        .toString()
        .trim();
    final make = (item['make'] ?? 'N/A').toString().trim();
    final stockIn = (item['stock_in'] ?? 0).toString();
    final stockOut = (item['stock_out'] ?? 0).toString();
    final condition = (item['condition_status'] ?? 'Good').toString().trim();
    final conditionTone = condition.toLowerCase() == 'damaged'
        ? AppTheme.errorColor
        : condition.toLowerCase() == 'fair'
        ? AppTheme.warningColor
        : AppTheme.successColor;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: pureDark ? AppTheme.pureDarkContainerHigh : scheme.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.light();
            _openDetail(item, avail);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: pureDark
                    ? AppTheme.pureDarkBorderColor
                    : scheme.outlineVariant,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: statusTone.withValues(
                          alpha: isDark ? 0.18 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: statusTone.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Icon(
                        Icons.inventory_2_rounded,
                        color: isDark
                            ? Color.lerp(statusTone, Colors.white, 0.25)
                            : statusTone,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.isNotEmpty ? name : 'Supply Item',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.category_outlined,
                                size: 12.5,
                                color: AppTheme.tealAccent,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '$category • $make',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11.5,
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    HospitalStatusBadge(label: statusLabel, color: statusTone),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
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
                        child: _InventoryStatCell(
                          label: 'In',
                          value: stockIn,
                          valueColor: scheme.onSurface,
                        ),
                      ),
                      Expanded(
                        child: _InventoryStatCell(
                          label: 'Out',
                          value: stockOut,
                          valueColor: scheme.onSurface,
                        ),
                      ),
                      Expanded(
                        child: _InventoryStatCell(
                          label: 'Avail',
                          value: '$avail',
                          valueColor: isDark
                              ? Color.lerp(statusTone, Colors.white, 0.25)!
                              : statusTone,
                        ),
                      ),
                      Expanded(
                        child: _InventoryStatCell(
                          label: 'Cond',
                          value: condition,
                          valueColor: isDark
                              ? Color.lerp(conditionTone, Colors.white, 0.25)!
                              : conditionTone,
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

class _InventoryStatCell extends StatelessWidget {
  const _InventoryStatCell({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 10.5,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: valueColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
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
    if (!['Good', 'Fair', 'Damaged'].contains(condition)) {
      condition = 'Good';
    }
    var submitting = false;
    final isEdit = itemData != null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final theme = Theme.of(ctx);
          final scheme = theme.colorScheme;
          final isDark = theme.brightness == Brightness.dark;
          final pureDark =
              (Get.isRegistered<ThemeController>() &&
                  Get.find<ThemeController>().isPureDark) ||
              theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
          final fieldStyle = theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
          );
          final stockInVal = int.tryParse(stockInController.text.trim()) ?? 0;
          final stockOutVal = int.tryParse(stockOutController.text.trim()) ?? 0;
          final netAvail = stockInVal - stockOutVal;
          final netLabel = netAvail <= 0
              ? 'Out of Stock'
              : (netAvail <= 10 ? 'Low Stock' : 'In Stock');
          final netTone = AppTheme.statusColor(netLabel);

          Future<void> submitForm() async {
            if (selectedCategoryId == null) {
              Get.snackbar(
                'Validation',
                'Please create or select an inventory category first.',
                snackPosition: SnackPosition.BOTTOM,
              );
              return;
            }
            final materialName = materialController.text.trim();
            if (materialName.isEmpty) {
              Get.snackbar(
                'Validation',
                'Material name is required.',
                snackPosition: SnackPosition.BOTTOM,
              );
              return;
            }
            final stockIn = int.tryParse(stockInController.text.trim()) ?? -1;
            final stockOut = int.tryParse(stockOutController.text.trim()) ?? 0;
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
                if (isEdit) 'id': itemData['id'],
                'category_id': selectedCategoryId,
                'material_name': materialName,
                'make': makeController.text.trim(),
                'stock_in': stockIn,
                'stock_out': stockOut,
                'condition_status': condition,
              };
              if (isEdit) {
                await api.updateInventoryItem(payload);
              } else {
                await api.addInventoryItem(payload);
              }
              if (ctx.mounted) Navigator.pop(ctx);
              onSaved?.call();
              Get.snackbar(
                'Success',
                isEdit ? 'Inventory updated' : 'Inventory item added',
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
          }

          return HospitalFormSheetScaffold(
            title: isEdit ? 'Update Inventory Item' : 'Add Inventory Item',
            subtitle: 'Category, stock ledger & equipment condition',
            icon: Icons.inventory_2_rounded,
            submitLabel: isEdit ? 'Update Stock' : 'Add Item',
            isSubmitting: submitting,
            onSubmit: submitForm,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HospitalFormSectionHeader(
                  title: 'Category & Material Info',
                  icon: Icons.category_outlined,
                  topPadding: 0,
                ),
                Row(
                  children: [
                    Expanded(
                      child: mutableCategories.isNotEmpty
                          ? DropdownButtonFormField<int>(
                              style: fieldStyle,
                              initialValue: selectedCategoryId,
                              isExpanded: true,
                              decoration: hospitalFormDecoration(
                                ctx,
                                labelText: 'Category *',
                                prefixIcon: Icons.folder_outlined,
                              ),
                              items: mutableCategories
                                  .map(
                                    (c) => DropdownMenuItem<int>(
                                      value:
                                          int.tryParse(c['id'].toString()) ?? 0,
                                      child: Text(
                                        (c['name'] ?? 'Category').toString(),
                                        overflow: TextOverflow.ellipsis,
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
                          : InputDecorator(
                              decoration: hospitalFormDecoration(
                                ctx,
                                labelText: 'Category *',
                                prefixIcon: Icons.folder_outlined,
                              ),
                              child: const Text('No category yet — add one'),
                            ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Add Category',
                      child: Material(
                        color: scheme.primary.withValues(
                          alpha: isDark ? 0.18 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () async {
                            final catCtrl = TextEditingController();
                            final created = await showDialog<String>(
                              context: ctx,
                              builder: (dCtx) => AlertDialog(
                                title: const Text('New Inventory Category'),
                                content: TextField(
                                  controller: catCtrl,
                                  autofocus: true,
                                  decoration: hospitalFormDecoration(
                                    dCtx,
                                    labelText: 'Category Name *',
                                    hintText: 'e.g. Consumables',
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(dCtx),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(
                                      dCtx,
                                      catCtrl.text.trim(),
                                    ),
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
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: scheme.primary.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Icon(
                              Icons.create_new_folder_outlined,
                              color: scheme.primary,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: materialController,
                  style: fieldStyle,
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Material Name *',
                    hintText: 'e.g. Nitrile Examination Gloves',
                    prefixIcon: Icons.inventory_2_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: makeController,
                  style: fieldStyle,
                  decoration: hospitalFormDecoration(
                    ctx,
                    labelText: 'Make / Brand',
                    hintText: 'e.g. MedPro / 3M ESPE',
                    prefixIcon: Icons.precision_manufacturing_outlined,
                  ),
                ),
                const HospitalFormSectionHeader(
                  title: 'Stock Ledger & Condition',
                  icon: Icons.swap_vert_rounded,
                  topPadding: 18,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: stockInController,
                        style: fieldStyle,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setModalState(() {}),
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'Stock In (>= 0) *',
                          prefixIcon: Icons.add_box_outlined,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: stockOutController,
                        style: fieldStyle,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setModalState(() {}),
                        decoration: hospitalFormDecoration(
                          ctx,
                          labelText: 'Stock Out (>= 0)',
                          prefixIcon: Icons.indeterminate_check_box_outlined,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: netTone.withValues(alpha: isDark ? 0.14 : 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: netTone.withValues(alpha: isDark ? 0.35 : 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.assessment_outlined, size: 16, color: netTone),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Net Available: $netAvail units',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Color.lerp(netTone, Colors.white, 0.25)
                                : netTone,
                          ),
                        ),
                      ),
                      HospitalStatusBadge(label: netLabel, color: netTone),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Condition Status',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final entry in [
                      ('Good', AppTheme.successColor),
                      ('Fair', AppTheme.warningColor),
                      ('Damaged', AppTheme.errorColor),
                    ]) ...[
                      if (entry.$1 != 'Good') const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: Center(
                            child: Text(
                              entry.$1,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: condition == entry.$1
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: condition == entry.$1
                                    ? (isDark
                                          ? Color.lerp(
                                              entry.$2,
                                              Colors.white,
                                              0.25,
                                            )
                                          : entry.$2)
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                          selected: condition == entry.$1,
                          showCheckmark: false,
                          backgroundColor: pureDark
                              ? AppTheme.pureDarkContainerHigh
                              : scheme.surface,
                          selectedColor: entry.$2.withValues(
                            alpha: isDark ? 0.22 : 0.14,
                          ),
                          side: BorderSide(
                            color: condition == entry.$1
                                ? entry.$2
                                : (pureDark
                                      ? AppTheme.pureDarkBorderColor
                                      : scheme.outlineVariant),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          onSelected: (_) {
                            HapticUtils.selection();
                            setModalState(() => condition = entry.$1);
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
