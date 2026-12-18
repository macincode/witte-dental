import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/treatment_workflow_service.dart';

/// Tooth Chart sub-views matching web `diagnosis.jsx`.
enum ToothChartViewMode { clinical, graphic, table }

/// Clinical category & findings catalog matching `ClinicalAnatomicalOdontogram.jsx`.
class ClinicalOdontogramCatalog {
  const ClinicalOdontogramCatalog._();

  static const upperRightAdult = [18, 17, 16, 15, 14, 13, 12, 11];
  static const upperLeftAdult = [21, 22, 23, 24, 25, 26, 27, 28];
  static const lowerRightAdult = [48, 47, 46, 45, 44, 43, 42, 41];
  static const lowerLeftAdult = [31, 32, 33, 34, 35, 36, 37, 38];

  static const upperRightChild = [55, 54, 53, 52, 51];
  static const upperLeftChild = [61, 62, 63, 64, 65];
  static const lowerRightChild = [85, 84, 83, 82, 81];
  static const lowerLeftChild = [71, 72, 73, 74, 75];

  static const categories = <Map<String, String>>[
    {'id': 'all', 'label': 'All'},
    {'id': 'periodontal', 'label': 'Periodontal'},
    {'id': 'pathology', 'label': 'Pathology'},
    {'id': 'restoration', 'label': 'Restoration'},
    {'id': 'endodontics', 'label': 'Endodontics'},
    {'id': 'status', 'label': 'Status'},
  ];

  static const Map<String, List<ClinicalFindingSpec>> findingsByCategory = {
    'periodontal': [
      ClinicalFindingSpec('pocket_4_5', 'Pocket 4-5mm', Color(0xFFF59E0B)),
      ClinicalFindingSpec('pocket_6_plus', 'Pocket 6mm+', Color(0xFFEF4444)),
      ClinicalFindingSpec('bop', 'Bleeding (BoP)', Color(0xFFDC2626)),
      ClinicalFindingSpec('furcation', 'Furcation', Color(0xFFD97706)),
      ClinicalFindingSpec('recession', 'Recession', Color(0xFFFB923C)),
    ],
    'pathology': [
      ClinicalFindingSpec('caries', 'Dental Caries', Color(0xFFEF4444)),
      ClinicalFindingSpec('periapical', 'Periapical Lesion', Color(0xFFDC2626)),
      ClinicalFindingSpec('fracture', 'Fracture', Color(0xFFF97316)),
      ClinicalFindingSpec('attrition', 'Attrition / Wear', Color(0xFFEAB308)),
    ],
    'restoration': [
      ClinicalFindingSpec('composite', 'Composite Filling', Color(0xFF06B6D4)),
      ClinicalFindingSpec('amalgam', 'Amalgam Filling', Color(0xFF64748B)),
      ClinicalFindingSpec('crown', 'Full Crown', Color(0xFFEAB308)),
      ClinicalFindingSpec('veneer', 'Veneer / Onlay', Color(0xFF38BDF8)),
      ClinicalFindingSpec('bridge', 'Bridge', Color(0xFF8B5CF6)),
    ],
    'endodontics': [
      ClinicalFindingSpec('rct_done', 'RCT Completed', Color(0xFFF97316)),
      ClinicalFindingSpec('rct_needed', 'RCT Needed', Color(0xFFFB7185)),
      ClinicalFindingSpec('post_core', 'Post & Core', Color(0xFFA855F7)),
      ClinicalFindingSpec(
        'pulpitis',
        'Irreversible Pulpitis',
        Color(0xFFE11D48),
      ),
    ],
    'status': [
      ClinicalFindingSpec('missing', 'Missing / Extracted', Color(0xFF94A3B8)),
      ClinicalFindingSpec('implant', 'Dental Implant', Color(0xFF14B8A6)),
      ClinicalFindingSpec('impacted', 'Impacted Tooth', Color(0xFFF59E0B)),
      ClinicalFindingSpec('mobile', 'Mobility (I-III)', Color(0xFFF43F5E)),
    ],
  };

  static const Map<String, List<String>> keywords = {
    'bop': ['bop', 'bleeding'],
    'pocket_4_5': ['4-5mm', 'moderate pocket'],
    'pocket_6_plus': ['6mm', 'deep pocket'],
    'furcation': ['furcation'],
    'recession': ['recession', 'gingival'],
    'caries': ['caries', 'decay', 'cavity'],
    'periapical': ['periapical', 'abscess', 'granuloma'],
    'fracture': ['fracture', 'crack', 'broken'],
    'attrition': ['attrition', 'wear'],
    'composite': ['composite', 'filling'],
    'amalgam': ['amalgam'],
    'crown': ['crown', 'cap'],
    'veneer': ['veneer', 'onlay'],
    'bridge': ['bridge'],
    'rct_done': ['rct completed', 'root canal done'],
    'rct_needed': ['rct', 'root canal', 'endo'],
    'post_core': ['post', 'core'],
    'pulpitis': ['pulpitis'],
    'missing': ['missing', 'extract'],
    'implant': ['implant'],
    'impacted': ['impacted'],
    'mobile': ['mobile', 'mobility'],
  };

  static List<ClinicalFindingSpec> allFindings() =>
      findingsByCategory.values.expand((list) => list).toList();

  static DiagnosisOption? matchDiagnosis(
    ClinicalFindingSpec spec,
    List<DiagnosisOption> toothDiagnoses,
  ) {
    final target = spec.label.toLowerCase();
    for (final d in toothDiagnoses) {
      if (d.name.toLowerCase() == target) return d;
    }
    final kws = keywords[spec.id] ?? const <String>[];
    for (final kw in kws) {
      for (final d in toothDiagnoses) {
        if (d.name.toLowerCase().contains(kw)) return d;
      }
    }
    return null;
  }

  static bool isUpperTooth(int fdi) =>
      (fdi >= 11 && fdi <= 28) || (fdi >= 51 && fdi <= 65);

  static String morphologyOf(int fdi) {
    final unit = fdi % 10;
    final isUpper = isUpperTooth(fdi);
    if (unit >= 6) {
      return isUpper ? 'upper-molar-3root' : 'lower-molar-2root';
    }
    if (unit == 4 || unit == 5) {
      return (isUpper && unit == 4) ? 'premolar-bifurcated' : 'premolar-single';
    }
    if (unit == 3) return 'canine';
    return 'incisor';
  }

  static bool isAnteriorTooth(int fdi) {
    final unit = fdi % 10;
    return unit >= 1 && unit <= 3;
  }
}

class ClinicalFindingSpec {
  const ClinicalFindingSpec(this.id, this.label, this.color);
  final String id;
  final String label;
  final Color color;
}

/// Interactive or read-only FDI Odontogram supporting `32-Tooth Clinical`,
/// `Graphic`, and `Tooth Table` views matching web `diagnosis.jsx`.
class ToothChartWidget extends StatefulWidget {
  const ToothChartWidget({
    this.isPediatric = false,
    this.readOnly = false,
    this.selectedTooth,
    this.selectedTeeth = const {},
    this.clinicalRecords = const {},
    this.selectedConditionsByTooth = const {},
    this.toothDiagnoses = const [],
    this.mappedTreatmentsByTooth = const {},
    this.onToothSelected,
    this.onSelectedTeethChanged,
    this.onClinicalRecordChanged,
    this.onToggleToothCondition,
    super.key,
  });

  final bool isPediatric;
  final bool readOnly;
  final String? selectedTooth;
  final Set<String> selectedTeeth;
  final Map<String, ToothClinicalRecord> clinicalRecords;
  final Map<String, List<DiagnosisOption>> selectedConditionsByTooth;
  final List<DiagnosisOption> toothDiagnoses;
  final Map<String, List<TreatmentMappingEntry>> mappedTreatmentsByTooth;
  final ValueChanged<String>? onToothSelected;
  final ValueChanged<Set<String>>? onSelectedTeethChanged;
  final void Function(String tooth, ToothClinicalRecord record)?
  onClinicalRecordChanged;
  final void Function(String tooth, DiagnosisOption condition)?
  onToggleToothCondition;

  @override
  State<ToothChartWidget> createState() => _ToothChartWidgetState();
}

class _ToothChartWidgetState extends State<ToothChartWidget> {
  late ToothChartViewMode _viewMode;
  bool _hasManualModeSelection = false;
  String? _activeTooth;
  String _activeCategory = 'all';
  final Set<String> _selectedTeeth = {};

  @override
  void initState() {
    super.initState();
    _viewMode = widget.isPediatric
        ? ToothChartViewMode.graphic
        : ToothChartViewMode.clinical;
    _activeTooth =
        widget.selectedTooth ??
        (widget.mappedTreatmentsByTooth.keys.isNotEmpty
            ? widget.mappedTreatmentsByTooth.keys.first
            : (widget.isPediatric ? '55' : '16'));
    _selectedTeeth.addAll(widget.selectedTeeth);
  }

  @override
  void didUpdateWidget(covariant ToothChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_hasManualModeSelection &&
        widget.isPediatric != oldWidget.isPediatric) {
      _viewMode = widget.isPediatric
          ? ToothChartViewMode.graphic
          : ToothChartViewMode.clinical;
    }
    if (widget.selectedTooth != null &&
        widget.selectedTooth != oldWidget.selectedTooth) {
      _activeTooth = widget.selectedTooth;
    }
    if (widget.selectedTeeth != oldWidget.selectedTeeth) {
      _selectedTeeth
        ..clear()
        ..addAll(widget.selectedTeeth);
    }
  }

  void _selectTooth(int fdi) {
    HapticFeedback.selectionClick();
    final key = '$fdi';
    setState(() {
      if (!widget.readOnly && !_selectedTeeth.add(key)) {
        _selectedTeeth.remove(key);
      }
      _activeTooth = key;
    });
    widget.onSelectedTeethChanged?.call(Set<String>.from(_selectedTeeth));
    widget.onToothSelected?.call(key);
  }

  void _focusTooth(String tooth) {
    setState(() => _activeTooth = tooth);
    widget.onToothSelected?.call(tooth);
  }

  ToothClinicalRecord _recordFor(String tooth) {
    final live = widget.clinicalRecords[tooth];
    if (live != null) return live;
    final mapped = widget.mappedTreatmentsByTooth[tooth];
    if (mapped != null) {
      for (final entry in mapped) {
        if (entry.clinicalChart != null) return entry.clinicalChart!;
      }
    }
    return const ToothClinicalRecord();
  }

  int _badgeCountFor(String tooth) {
    final draftCount = widget.selectedConditionsByTooth[tooth]?.length ?? 0;
    final mappedCount = widget.mappedTreatmentsByTooth[tooth]?.length ?? 0;
    final rec = _recordFor(tooth);
    return draftCount > 0
        ? draftCount
        : (mappedCount > 0 ? mappedCount : rec.findings.length);
  }

  bool _isHighlighted(String tooth) {
    return (widget.selectedConditionsByTooth[tooth]?.isNotEmpty ?? false) ||
        (widget.mappedTreatmentsByTooth[tooth]?.isNotEmpty ?? false) ||
        _recordFor(tooth).hasAnyAnnotation;
  }

  bool _isSelected(String tooth) => _selectedTeeth.contains(tooth);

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
    final active = _activeTooth ?? (widget.isPediatric ? '55' : '16');
    final activeInt = int.tryParse(active) ?? 16;
    final activeRecord = _recordFor(active);

    const availableModes = ToothChartViewMode.values;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // View mode switcher: 32-Tooth Clinical | Graphic | Tooth Table
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              SegmentedButton<ToothChartViewMode>(
                showSelectedIcon: false,
                segments: availableModes.map((mode) {
                  final (label, icon) = switch (mode) {
                    ToothChartViewMode.clinical => (
                      '32-Tooth Clinical',
                      Icons.biotech_outlined,
                    ),
                    ToothChartViewMode.graphic => (
                      widget.isPediatric ? 'Graphic (Child)' : 'Graphic',
                      Icons.grid_view_rounded,
                    ),
                    ToothChartViewMode.table => (
                      'Tooth Table',
                      Icons.table_chart_outlined,
                    ),
                  };
                  return ButtonSegment<ToothChartViewMode>(
                    value: mode,
                    icon: Icon(icon, size: 16),
                    label: Text(label, style: const TextStyle(fontSize: 12)),
                  );
                }).toList(),
                selected: {_viewMode},
                onSelectionChanged: (set) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _hasManualModeSelection = true;
                    _viewMode = set.first;
                  });
                },
              ),
            ],
          ),
        ),
        if (!widget.readOnly) ...[
          const SizedBox(height: 8),
          Text(
            'Tap teeth to select multiple. The last tapped tooth is active for details.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_selectedTeeth.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _selectedTeeth.map((tooth) {
                return InputChip(
                  label: Text('Tooth #$tooth'),
                  selected: tooth == _activeTooth,
                  onDeleted: () {
                    setState(() => _selectedTeeth.remove(tooth));
                    widget.onSelectedTeethChanged?.call(
                      Set<String>.from(_selectedTeeth),
                    );
                  },
                  onPressed: () => _focusTooth(tooth),
                );
              }).toList(),
            ),
          ],
        ],
        const SizedBox(height: 12),

        // Arch visualization
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: switch (_viewMode) {
            ToothChartViewMode.clinical => _buildClinicalArch(context, active),
            ToothChartViewMode.graphic => _buildGraphicArch(context, active),
            ToothChartViewMode.table => _buildToothTable(context, active),
          },
        ),

        const SizedBox(height: 12),

        // Focused Tooth Inspector (surfaces + probing + clinical findings / mapped details)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Tooth #$active',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _toothDisplayName(activeInt),
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),

                if (_viewMode == ToothChartViewMode.clinical) ...[
                  const SizedBox(height: 12),
                  _buildClinicalInspector(
                    context,
                    active,
                    activeInt,
                    activeRecord,
                  ),
                ],

                // Mapped treatment plans on this tooth (both modes)
                if ((widget.mappedTreatmentsByTooth[active] ?? const [])
                    .isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Mapped Treatments on Tooth #$active',
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  ...widget.mappedTreatmentsByTooth[active]!.map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Icon(
                            entry.isBooked
                                ? Icons.event_available_rounded
                                : Icons.medical_information_outlined,
                            size: 16,
                            color: entry.isBooked
                                ? AppTheme.successColor
                                : scheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${entry.problemName} • ${entry.methodSummary.isNotEmpty ? entry.methodSummary : entry.planNames.join(', ')}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            entry.isBooked ? entry.status : 'Waiting',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: entry.isBooked
                                  ? AppTheme.successColor
                                  : AppTheme.warningColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // Tooth-Specific Database Conditions (interactive mode only)
                if (!widget.readOnly && widget.toothDiagnoses.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Tooth Diagnosis Conditions (Tap to Add/Remove)',
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: widget.toothDiagnoses.map((diag) {
                      final selectedList =
                          widget.selectedConditionsByTooth[active] ?? const [];
                      final isSelected = selectedList.any(
                        (d) => d.id == diag.id,
                      );
                      return FilterChip(
                        selected: isSelected,
                        showCheckmark: false,
                        label: Text(
                          diag.name,
                          style: const TextStyle(fontSize: 12),
                        ),
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          widget.onToggleToothCondition?.call(active, diag);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
        ),
      ],
    );
  }

  Widget _buildClinicalArch(BuildContext context, String activeTooth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _archRowLabel(context, 'Maxillary (Upper) Arch • R 18–11 | L 21–28'),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...ClinicalOdontogramCatalog.upperRightAdult.map(
                (fdi) => _buildClinicalToothCell(context, fdi, activeTooth),
              ),
              _quadrantDivider(context),
              ...ClinicalOdontogramCatalog.upperLeftAdult.map(
                (fdi) => _buildClinicalToothCell(context, fdi, activeTooth),
              ),
            ],
          ),
        ),
        const Divider(height: 20),
        _archRowLabel(context, 'Mandibular (Lower) Arch • R 48–41 | L 31–38'),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...ClinicalOdontogramCatalog.lowerRightAdult.map(
                (fdi) => _buildClinicalToothCell(context, fdi, activeTooth),
              ),
              _quadrantDivider(context),
              ...ClinicalOdontogramCatalog.lowerLeftAdult.map(
                (fdi) => _buildClinicalToothCell(context, fdi, activeTooth),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClinicalToothCell(
    BuildContext context,
    int fdi,
    String activeTooth,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final key = '$fdi';
    final isActive = key == activeTooth;
    final isSelected = _isSelected(key);
    final highlighted = _isHighlighted(key);
    final record = _recordFor(key);
    final isUpper = ClinicalOdontogramCatalog.isUpperTooth(fdi);
    final count = _badgeCountFor(key);

    return GestureDetector(
      onTap: () => _selectTooth(fdi),
      child: Container(
        width: 38,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
        decoration: BoxDecoration(
          color: isActive
              ? scheme.primary.withValues(alpha: 0.14)
              : isSelected
              ? scheme.primary.withValues(alpha: 0.10)
              : highlighted
              ? scheme.secondary.withValues(alpha: 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive
                ? scheme.primary
                : isSelected
                ? scheme.primary.withValues(alpha: 0.8)
                : highlighted
                ? scheme.primary.withValues(alpha: 0.5)
                : scheme.outlineVariant.withValues(alpha: 0.5),
            width: isActive ? 1.8 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isUpper)
              Text(
                key,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                  color: isActive ? scheme.primary : scheme.onSurface,
                ),
              ),
            SizedBox(
              width: 30,
              height: 44,
              child: CustomPaint(
                painter: _ToothAnatomyPainter(
                  fdi: fdi,
                  record: record,
                  isActive: isActive,
                  isHighlighted: highlighted,
                  strokeColor: isActive
                      ? scheme.primary
                      : (highlighted
                            ? scheme.secondary
                            : scheme.onSurfaceVariant),
                  surfaceColor: scheme.surface,
                ),
              ),
            ),
            if (isUpper)
              Text(
                key,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                  color: isActive ? scheme.primary : scheme.onSurface,
                ),
              ),
            if (count > 0)
              Container(
                margin: const EdgeInsets.only(top: 2),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 9,
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGraphicArch(BuildContext context, String activeTooth) {
    final ur = widget.isPediatric
        ? ClinicalOdontogramCatalog.upperRightChild
        : ClinicalOdontogramCatalog.upperRightAdult;
    final ul = widget.isPediatric
        ? ClinicalOdontogramCatalog.upperLeftChild
        : ClinicalOdontogramCatalog.upperLeftAdult;
    final lr = widget.isPediatric
        ? ClinicalOdontogramCatalog.lowerRightChild
        : ClinicalOdontogramCatalog.lowerRightAdult;
    final ll = widget.isPediatric
        ? ClinicalOdontogramCatalog.lowerLeftChild
        : ClinicalOdontogramCatalog.lowerLeftAdult;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _archRowLabel(context, 'Upper Arch'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ...ur,
            ...ul,
          ].map((fdi) => _buildGraphicTile(context, fdi, activeTooth)).toList(),
        ),
        const Divider(height: 20),
        _archRowLabel(context, 'Lower Arch'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ...lr,
            ...ll,
          ].map((fdi) => _buildGraphicTile(context, fdi, activeTooth)).toList(),
        ),
      ],
    );
  }

  Widget _buildGraphicTile(BuildContext context, int fdi, String activeTooth) {
    final scheme = Theme.of(context).colorScheme;
    final key = '$fdi';
    final isActive = key == activeTooth;
    final isSelected = _isSelected(key);
    final highlighted = _isHighlighted(key);
    final count = _badgeCountFor(key);

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _selectTooth(fdi),
      child: Container(
        width: 48,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: isActive
              ? scheme.primary.withValues(alpha: 0.16)
              : isSelected
              ? scheme.primary.withValues(alpha: 0.12)
              : highlighted
              ? scheme.secondaryContainer.withValues(alpha: 0.45)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive
                ? scheme.primary
                : isSelected
                ? scheme.primary.withValues(alpha: 0.8)
                : highlighted
                ? scheme.secondary
                : scheme.outlineVariant,
            width: isActive ? 1.8 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.health_and_safety_outlined,
              size: 18,
              color: isActive
                  ? scheme.primary
                  : highlighted
                  ? scheme.secondary
                  : scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 2),
            Text(
              key,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isActive ? scheme.primary : scheme.onSurface,
              ),
            ),
            if (count > 0)
              Text(
                '$count item${count > 1 ? 's' : ''}',
                style: TextStyle(fontSize: 9, color: scheme.primary),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildToothTable(BuildContext context, String activeTooth) {
    final upper = widget.isPediatric
        ? [
            ...ClinicalOdontogramCatalog.upperRightChild,
            ...ClinicalOdontogramCatalog.upperLeftChild,
          ]
        : [
            ...ClinicalOdontogramCatalog.upperRightAdult,
            ...ClinicalOdontogramCatalog.upperLeftAdult,
          ];
    final lower = widget.isPediatric
        ? [
            ...ClinicalOdontogramCatalog.lowerRightChild,
            ...ClinicalOdontogramCatalog.lowerLeftChild,
          ]
        : [
            ...ClinicalOdontogramCatalog.lowerRightAdult,
            ...ClinicalOdontogramCatalog.lowerLeftAdult,
          ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTableRow(context, upper, activeTooth),
          const SizedBox(height: 6),
          _buildTableRow(context, lower, activeTooth),
        ],
      ),
    );
  }

  Widget _buildTableRow(
    BuildContext context,
    List<int> teeth,
    String activeTooth,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: teeth.map((fdi) {
        final key = '$fdi';
        final isActive = key == activeTooth;
        final isSelected = _isSelected(key);
        final highlighted = _isHighlighted(key);
        final count = _badgeCountFor(key);
        return InkWell(
          onTap: () => _selectTooth(fdi),
          child: Container(
            width: 38,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isActive
                  ? scheme.primary
                  : isSelected
                  ? scheme.primary.withValues(alpha: 0.18)
                  : highlighted
                  ? scheme.primary.withValues(alpha: 0.14)
                  : scheme.surface,
              border: Border.all(
                color: isActive || isSelected
                    ? scheme.primary
                    : scheme.outlineVariant,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  key,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isActive ? scheme.onPrimary : scheme.onSurface,
                  ),
                ),
                if (count > 0)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: isActive ? scheme.onPrimary : scheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildClinicalInspector(
    BuildContext context,
    String tooth,
    int fdi,
    ToothClinicalRecord record,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final centerSurface = ClinicalOdontogramCatalog.isAnteriorTooth(fdi)
        ? 'I'
        : 'O';
    final visibleFindings = _activeCategory == 'all'
        ? ClinicalOdontogramCatalog.allFindings()
        : (ClinicalOdontogramCatalog.findingsByCategory[_activeCategory] ??
              const []);

    void updateRecord(ToothClinicalRecord next) {
      if (widget.readOnly) return;
      HapticFeedback.selectionClick();
      widget.onClinicalRecordChanged?.call(tooth, next);
    }

    void toggleSurface(String surface) {
      final next = List<String>.from(record.surfaces);
      if (next.contains(surface)) {
        next.remove(surface);
      } else {
        next.add(surface);
      }
      updateRecord(record.copyWith(surfaces: next));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 5-surface occlusal diagram + 3-site periodontal probing
        Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Surfaces (M / D / B / L / $centerSurface)',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: ['M', 'D', 'B', 'L', centerSurface].map((s) {
                    final selected = record.surfaces.contains(s);
                    return ChoiceChip(
                      label: Text(s, style: const TextStyle(fontSize: 11)),
                      selected: selected,
                      onSelected: widget.readOnly
                          ? null
                          : (_) => toggleSurface(s),
                    );
                  }).toList(),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Probing Depths (mm)',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _showPerioHelpSheet(context),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.help_outline_rounded,
                          size: 16,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: EdgeInsets.only(right: i < 2 ? 8 : 0),
                        child: _ProbingDepthStepper(
                          label: const ['MB', 'B', 'DB'][i],
                          value: record.depths[i],
                          readOnly: widget.readOnly,
                          onChanged: (val) {
                            final nextDepths = List<int>.from(record.depths);
                            nextDepths[i] = val;
                            updateRecord(record.copyWith(depths: nextDepths));
                          },
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 5 Clinical Categories
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ClinicalOdontogramCatalog.categories.map((cat) {
              final id = cat['id']!;
              final isSelected = _activeCategory == id;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(
                    cat['label']!,
                    style: const TextStyle(fontSize: 11),
                  ),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _activeCategory = id),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 8),

        // Category Clinical Findings
        if (visibleFindings.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: visibleFindings
                .where((f) {
                  if (!widget.readOnly) return true;
                  return record.findings.contains(f.id);
                })
                .map((spec) {
                  final isActiveFinding = record.findings.contains(spec.id);
                  return FilterChip(
                    selected: isActiveFinding,
                    selectedColor: spec.color.withValues(alpha: 0.2),
                    avatar: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: spec.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    label: Text(
                      spec.label,
                      style: TextStyle(
                        fontSize: 11,
                        color: isActiveFinding ? scheme.onSurface : null,
                      ),
                    ),
                    onSelected: widget.readOnly
                        ? null
                        : (_) {
                            final next = List<String>.from(record.findings);
                            if (isActiveFinding) {
                              next.remove(spec.id);
                            } else {
                              next.add(spec.id);
                              final dbDiag =
                                  ClinicalOdontogramCatalog.matchDiagnosis(
                                    spec,
                                    widget.toothDiagnoses,
                                  );
                              if (dbDiag != null) {
                                final alreadyAdded =
                                    (widget.selectedConditionsByTooth[tooth] ??
                                            const [])
                                        .any((d) => d.id == dbDiag.id);
                                if (!alreadyAdded) {
                                  widget.onToggleToothCondition?.call(
                                    tooth,
                                    dbDiag,
                                  );
                                }
                              }
                            }
                            updateRecord(record.copyWith(findings: next));
                          },
                  );
                })
                .toList(),
          ),
      ],
    );
  }

  void _showPerioHelpSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => const Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Perio Chart & Probing Depth Guide',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 10),
            Text(
              '• What It Measures: Periodontal pocket depth around each tooth in millimeters (mm) using FDI tooth numbers. Leave unmeasured teeth blank.',
              style: TextStyle(fontSize: 13),
            ),
            SizedBox(height: 6),
            Text(
              '• Depth Values (0–15 mm): 1–3 mm (Green) = Healthy gum; 4–5 mm (Amber) = Mild/moderate pocket; 6+ mm (Red) = Deep pocket needing periodontal care.',
              style: TextStyle(fontSize: 13),
            ),
            SizedBox(height: 6),
            Text(
              '• Site Codes: MB = Mesio-Buccal (front-outer), B = Mid-Buccal (center-outer), DB = Disto-Buccal (back-outer). Full 6-point web charting also logs DL, L, ML (tongue side), BOP (bleeding), Plaque, Mobility (0–III) & Furcation.',
              style: TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _archRowLabel(BuildContext context, String label) {
    return Text(
      label,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }

  Widget _quadrantDivider(BuildContext context) {
    return Container(
      width: 2,
      height: 54,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }

  String _toothDisplayName(int fdi) {
    final unit = fdi % 10;
    final arch = ClinicalOdontogramCatalog.isUpperTooth(fdi)
        ? 'Upper'
        : 'Lower';
    if (fdi >= 51) {
      const childNames = {
        1: 'Primary Central Incisor',
        2: 'Primary Lateral Incisor',
        3: 'Primary Canine',
        4: 'Primary 1st Molar',
        5: 'Primary 2nd Molar',
      };
      return '$arch ${childNames[unit] ?? 'Primary Tooth'}';
    }
    const adultNames = {
      1: 'Central Incisor',
      2: 'Lateral Incisor',
      3: 'Canine',
      4: '1st Premolar',
      5: '2nd Premolar',
      6: '1st Molar',
      7: '2nd Molar',
      8: '3rd Molar (Wisdom)',
    };
    return '$arch ${adultNames[unit] ?? 'Tooth'}';
  }
}

class _ProbingDepthStepper extends StatelessWidget {
  const _ProbingDepthStepper({
    required this.label,
    required this.value,
    required this.readOnly,
    required this.onChanged,
  });

  final String label;
  final int value;
  final bool readOnly;
  final ValueChanged<int> onChanged;

  Color _depthColor() {
    if (value >= 6) return Colors.red;
    if (value >= 4) return Colors.amber.shade700;
    return Colors.green;
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = _depthColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
        color: badgeColor.withValues(alpha: 0.08),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label:',
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
          if (!readOnly)
            InkWell(
              onTap: value > 1 ? () => onChanged(value - 1) : null,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 3),
                child: Icon(Icons.remove, size: 13),
              ),
            ),
          Text(
            '${value}mm',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: badgeColor,
            ),
          ),
          if (!readOnly)
            InkWell(
              onTap: value < 12 ? () => onChanged(value + 1) : null,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 3),
                child: Icon(Icons.add, size: 13),
              ),
            ),
        ],
      ),
    );
  }
}

/// CustomPainter drawing anatomical crown + roots (1, 2, or 3 roots) and
/// overlaying clinical condition markers (caries, crown, RCT, implant, missing, perio).
class _ToothAnatomyPainter extends CustomPainter {
  const _ToothAnatomyPainter({
    required this.fdi,
    required this.record,
    required this.isActive,
    required this.isHighlighted,
    required this.strokeColor,
    required this.surfaceColor,
  });

  final int fdi;
  final ToothClinicalRecord record;
  final bool isActive;
  final bool isHighlighted;
  final Color strokeColor;
  final Color surfaceColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final isUpper = ClinicalOdontogramCatalog.isUpperTooth(fdi);
    final morph = ClinicalOdontogramCatalog.morphologyOf(fdi);
    final findings = record.findings.toSet();

    final hasMissing = findings.contains('missing');
    final hasImplant = findings.contains('implant');
    final hasCrown = findings.contains('crown') || findings.contains('bridge');
    final hasFilling =
        findings.contains('composite') ||
        findings.contains('amalgam') ||
        findings.contains('veneer');
    final hasRct =
        findings.contains('rct_done') ||
        findings.contains('rct_needed') ||
        findings.contains('post_core');
    final hasCaries =
        findings.contains('caries') || findings.contains('fracture');
    final hasPerio =
        findings.contains('pocket_4_5') ||
        findings.contains('pocket_6_plus') ||
        findings.contains('bop') ||
        findings.contains('furcation') ||
        record.depths.any((d) => d >= 4);

    final crownBounds = Rect.fromLTRB(
      w * 0.16,
      isUpper ? h * 0.48 : h * 0.12,
      w * 0.84,
      isUpper ? h * 0.88 : h * 0.52,
    );
    final fillPaint = Paint()
      ..color = hasCrown
          ? const Color(0xFFFDE047)
          : hasMissing
          ? strokeColor.withValues(alpha: 0.08)
          : surfaceColor;
    if (!hasCrown && !hasMissing) {
      fillPaint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isActive
            ? const [Color(0xFFE0F2FE), Color(0xFFBAE6FD), Color(0xFF7DD3FC)]
            : const [Color(0xFFFFFFFF), Color(0xFFEEF2F6), Color(0xFFD5DDE7)],
      ).createShader(crownBounds);
    }
    final outlinePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = isActive ? 1.8 : 1.25;

    final crownTop = isUpper ? h * 0.48 : h * 0.12;
    final crownBottom = isUpper ? h * 0.88 : h * 0.52;
    final rootBase = isUpper ? h * 0.50 : h * 0.50;
    final rootTip = isUpper ? h * 0.08 : h * 0.92;
    final rootBounds = Rect.fromLTRB(
      w * 0.16,
      isUpper ? rootTip : rootBase,
      w * 0.84,
      isUpper ? rootBase : rootTip,
    );
    final rootFillPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = const LinearGradient(
        colors: [Color(0xFFD9AA4D), Color(0xFFF5D57A), Color(0xFFC9963B)],
      ).createShader(rootBounds);
    final rootOutlinePaint = Paint()
      ..color = isActive ? strokeColor : const Color(0xFFB8862D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isActive ? 1.5 : 1.15;

    // Roots
    if (!hasMissing) {
      if (hasImplant) {
        final fixturePaint = Paint()
          ..color = const Color(0xFF14B8A6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;
        final rect = Rect.fromLTWH(
          w * 0.36,
          isUpper ? rootTip : rootBase,
          w * 0.28,
          (rootTip - rootBase).abs(),
        );
        canvas.drawRect(rect, fixturePaint);
      } else {
        final rootPath = Path();
        if (morph == 'upper-molar-3root') {
          rootPath
            ..moveTo(w * 0.24, rootBase)
            ..quadraticBezierTo(
              w * 0.20,
              (rootBase + rootTip) / 2,
              w * 0.28,
              rootTip,
            )
            ..lineTo(w * 0.38, rootBase)
            ..close()
            ..moveTo(w * 0.42, rootBase)
            ..lineTo(w * 0.50, rootTip * (isUpper ? 0.95 : 1.02))
            ..lineTo(w * 0.58, rootBase)
            ..close()
            ..moveTo(w * 0.62, rootBase)
            ..lineTo(w * 0.72, rootTip)
            ..quadraticBezierTo(
              w * 0.80,
              (rootBase + rootTip) / 2,
              w * 0.76,
              rootBase,
            )
            ..close();
        } else if (morph == 'lower-molar-2root' ||
            morph == 'premolar-bifurcated') {
          rootPath
            ..moveTo(w * 0.26, rootBase)
            ..lineTo(w * 0.34, rootTip)
            ..lineTo(w * 0.48, rootBase)
            ..close()
            ..moveTo(w * 0.52, rootBase)
            ..lineTo(w * 0.66, rootTip)
            ..lineTo(w * 0.74, rootBase)
            ..close();
        } else {
          rootPath
            ..moveTo(w * 0.32, rootBase)
            ..lineTo(w * 0.50, rootTip)
            ..lineTo(w * 0.68, rootBase)
            ..close();
        }
        canvas
          ..drawPath(rootPath, rootFillPaint)
          ..drawPath(rootPath, rootOutlinePaint);
      }
    }

    // Crown body
    final crownRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.16, crownTop, w * 0.84, crownBottom),
      const Radius.circular(6),
    );
    canvas
      ..drawRRect(crownRect, fillPaint)
      ..drawRRect(crownRect, outlinePaint);

    // Clinical Overlays
    if (hasMissing) {
      final crossPaint = Paint()
        ..color = Colors.redAccent
        ..strokeWidth = 1.8;
      canvas
        ..drawLine(
          Offset(w * 0.2, crownTop),
          Offset(w * 0.8, crownBottom),
          crossPaint,
        )
        ..drawLine(
          Offset(w * 0.8, crownTop),
          Offset(w * 0.2, crownBottom),
          crossPaint,
        );
    } else {
      if (hasCaries || record.surfaces.isNotEmpty) {
        final dotPaint = Paint()
          ..color = hasCaries ? Colors.red : const Color(0xFF06B6D4);
        canvas.drawCircle(
          Offset(w * 0.5, (crownTop + crownBottom) / 2),
          hasCaries ? 4.2 : 3.2,
          dotPaint,
        );
      } else if (hasFilling) {
        canvas.drawCircle(
          Offset(w * 0.5, (crownTop + crownBottom) / 2),
          3.4,
          Paint()..color = const Color(0xFF06B6D4),
        );
      }

      if (hasRct) {
        final rctPaint = Paint()
          ..color = const Color(0xFFF97316)
          ..strokeWidth = 2.0;
        canvas.drawLine(
          Offset(w * 0.5, (crownTop + crownBottom) / 2),
          Offset(w * 0.5, isUpper ? h * 0.16 : h * 0.84),
          rctPaint,
        );
      }
    }

    if (hasPerio) {
      final perioPaint = Paint()
        ..color = Colors.amber.shade700
        ..strokeWidth = 2.0;
      final gumY = isUpper ? crownTop : crownBottom;
      canvas.drawLine(
        Offset(w * 0.12, gumY),
        Offset(w * 0.88, gumY),
        perioPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ToothAnatomyPainter oldDelegate) {
    return oldDelegate.fdi != fdi ||
        oldDelegate.record != record ||
        oldDelegate.isActive != isActive ||
        oldDelegate.isHighlighted != isHighlighted ||
        oldDelegate.strokeColor != strokeColor;
  }
}
