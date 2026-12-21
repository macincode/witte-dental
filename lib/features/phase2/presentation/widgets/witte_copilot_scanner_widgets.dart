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
    final dockSurface = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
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
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: dockSurface,
          border: Border(top: BorderSide(color: dockBorder)),
          boxShadow: pureDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.radar_rounded,
                  size: 17,
                  color: Color(0xFF2563EB),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Witte Scanner',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: TextField(
                      controller: _queryCtrl,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _openScanner(),
                      style: const TextStyle(fontSize: 12),
                      decoration: InputDecoration(
                        hintText:
                            'Scan UHID, unpaid >5000, critical, expiry...',
                        isDense: true,
                        filled: true,
                        fillColor: inputFill,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        prefixIcon: const Icon(Icons.search_rounded, size: 16),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: dockBorder),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: _openScanner,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 36),
                  ),
                  child: const Text(
                    'Scan',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _MiniSelect<String>(
                    value: _scope,
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('All Scopes')),
                      DropdownMenuItem(
                        value: 'revenue',
                        child: Text('Revenue'),
                      ),
                      DropdownMenuItem(value: 'crm', child: Text('CRM')),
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
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('Score ≥ 0')),
                      DropdownMenuItem(value: 70, child: Text('Score ≥ 70')),
                      DropdownMenuItem(value: 85, child: Text('Critical ≥ 85')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _minScore = v);
                    },
                  ),
                ],
              ),
            ),
          ],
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
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: pureDark
            ? AppTheme.pureDarkContainerHigh
            : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: pureDark
              ? AppTheme.pureDarkBorderColor
              : scheme.outlineVariant,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isDense: true,
          value: value,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
