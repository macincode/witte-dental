import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/storage_keys.dart';
import '../../../../core/storage/hive_service.dart';
import '../../../../core/theme/app_theme.dart';

/// Persisted preference controlling whether the Witte Scanner bottom dock bar
/// is rendered on Admin, Doctor, and Staff dashboards.
class WitteScannerPrefs {
  WitteScannerPrefs._();

  static RxBool? _enabledRx;

  static RxBool get enabledRx {
    if (_enabledRx != null) return _enabledRx!;
    var initial = true;
    try {
      initial =
          HiveService.getSetting<bool>(StorageKeys.witteScannerDockEnabled) ??
          true;
    } catch (_) {}
    _enabledRx = initial.obs;
    return _enabledRx!;
  }

  static bool get isDockEnabled => enabledRx.value;

  static void setDockEnabled(bool enabled) {
    enabledRx.value = enabled;
    try {
      unawaited(
        HiveService.saveSetting(StorageKeys.witteScannerDockEnabled, enabled),
      );
    } catch (_) {}
  }
}

class FloatingCopilotFab extends StatelessWidget {
  const FloatingCopilotFab({
    this.compact = false,
    this.circular = false,
    this.dockAware = false,
    this.label = 'Co-Pilot',
    this.heroTag,
    super.key,
  });

  final bool compact;
  final bool circular;
  final bool dockAware;
  final String label;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final fab = circular
        ? FloatingActionButton(
            heroTag: heroTag,
            tooltip: label,
            shape: const CircleBorder(),
            backgroundColor: const Color(0xFF4F46E5),
            foregroundColor: Colors.white,
            elevation: 5,
            onPressed: () => Get.toNamed(AppConstants.witteCopilotRoute),
            child: const Icon(Icons.auto_awesome_rounded, size: 24),
          )
        : compact
        ? FloatingActionButton.small(
            heroTag: heroTag,
            tooltip: 'AI Clinical Co-Pilot',
            backgroundColor: const Color(0xFF4F46E5),
            foregroundColor: Colors.white,
            onPressed: () => Get.toNamed(AppConstants.witteCopilotRoute),
            child: const Icon(Icons.auto_awesome_rounded, size: 20),
          )
        : FloatingActionButton.extended(
            heroTag: heroTag,
            backgroundColor: const Color(0xFF4F46E5),
            foregroundColor: Colors.white,
            elevation: 5,
            onPressed: () => Get.toNamed(AppConstants.witteCopilotRoute),
            icon: const Icon(Icons.auto_awesome_rounded, size: 19),
            label: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          );

    if (!dockAware) return fab;
    return Obx(
      () => Padding(
        padding: EdgeInsets.only(
          bottom: WitteScannerPrefs.isDockEnabled ? 104 : 0,
        ),
        child: fab,
      ),
    );
  }
}

class WitteScannerBottomDockBar extends StatefulWidget {
  const WitteScannerBottomDockBar({super.key});

  @override
  State<WitteScannerBottomDockBar> createState() =>
      _WitteScannerBottomDockBarState();
}

class _WitteScannerBottomDockBarState extends State<WitteScannerBottomDockBar> {
  final TextEditingController _queryCtrl = TextEditingController();
  String _scope = 'all';
  int _days = 30;
  int _minScore = 0;

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  void _openScanner() {
    Get.toNamed(
      AppConstants.witteScannerRoute,
      arguments: {
        'q': _queryCtrl.text.trim(),
        'scope': _scope,
        'days': _days,
        'min_score': _minScore,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final dockSurface = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surface;
    final dockBorder = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final inputFill = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.45);

    return Obx(() {
      if (!WitteScannerPrefs.isDockEnabled) {
        return const SizedBox.shrink();
      }
      return SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
          decoration: BoxDecoration(
            color: dockSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            border: Border.all(color: dockBorder),
            boxShadow: pureDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, -3),
                    ),
                  ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(
                      Icons.radar_rounded,
                      size: 14,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'Witte Scanner',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _MiniSelect<String>(
                              value: _scope,
                              active: _scope != 'all',
                              items: const [
                                DropdownMenuItem(
                                  value: 'all',
                                  child: Text('All Scopes'),
                                ),
                                DropdownMenuItem(
                                  value: 'revenue',
                                  child: Text('Revenue'),
                                ),
                                DropdownMenuItem(
                                  value: 'crm',
                                  child: Text('CRM'),
                                ),
                                DropdownMenuItem(
                                  value: 'clinical',
                                  child: Text('Clinical'),
                                ),
                                DropdownMenuItem(
                                  value: 'inventory',
                                  child: Text('FEFO/Inv'),
                                ),
                                DropdownMenuItem(
                                  value: 'compliance',
                                  child: Text('Compliance'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _scope = v);
                              },
                            ),
                            const SizedBox(width: 6),
                            _MiniSelect<int>(
                              value: _days,
                              active: _days != 30,
                              items: const [
                                DropdownMenuItem(value: 7, child: Text('7d')),
                                DropdownMenuItem(value: 30, child: Text('30d')),
                                DropdownMenuItem(value: 90, child: Text('90d')),
                                DropdownMenuItem(value: 365, child: Text('1y')),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _days = v);
                              },
                            ),
                            const SizedBox(width: 6),
                            _MiniSelect<int>(
                              value: _minScore,
                              active: _minScore > 0,
                              items: const [
                                DropdownMenuItem(
                                  value: 0,
                                  child: Text('Score ≥ 0'),
                                ),
                                DropdownMenuItem(
                                  value: 70,
                                  child: Text('Score ≥ 70'),
                                ),
                                DropdownMenuItem(
                                  value: 85,
                                  child: Text('Critical ≥ 85'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _minScore = v);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _queryCtrl,
                        textInputAction: TextInputAction.search,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _openScanner(),
                        style: const TextStyle(fontSize: 12),
                        decoration: InputDecoration(
                          hintText:
                              'Search UHID, unpaid >5000, critical, expiry...',
                          isDense: true,
                          filled: true,
                          fillColor: inputFill,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 16,
                            color: scheme.primary,
                          ),
                          suffixIcon: _queryCtrl.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear',
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 15,
                                  ),
                                  onPressed: () => setState(_queryCtrl.clear),
                                )
                              : null,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: dockBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: scheme.primary,
                              width: 1.3,
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _openScanner,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 38),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.radar_rounded, size: 15),
                    label: const Text(
                      'Scan',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _MiniSelect<T> extends StatelessWidget {
  const _MiniSelect({
    required this.value,
    required this.items,
    required this.onChanged,
    this.active = false,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final bg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.55);
    final border = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: active ? scheme.primary.withValues(alpha: 0.14) : bg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: active ? scheme.primary.withValues(alpha: 0.85) : border,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isDense: true,
          value: value,
          dropdownColor: pureDark
              ? AppTheme.pureDarkContainerHigh
              : scheme.surface,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 14,
            color: active ? scheme.primary : scheme.onSurfaceVariant,
          ),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: active ? scheme.primary : scheme.onSurface,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
