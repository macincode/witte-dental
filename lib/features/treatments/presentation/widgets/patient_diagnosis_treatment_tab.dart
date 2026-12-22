import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../data/treatment_workflow_service.dart';
import 'tooth_chart_widget.dart';
import 'treatment_booking_sheet.dart';

/// Complete web-parity Treatment Workflow tab for Patient Details:
/// 1. Diagnosis (General Dentistry + 32-Tooth Clinical / Graphic / Tooth Table)
/// 2. Treatment Plan Mapping (Plan -> Procedure -> Method & Pricing)
/// 3. Treatment Summary (Book Appointment, Edit Mapping, Delete Mapping)
///
/// Honors web permissions (`ClinicalAccessPolicy.canManageClinicalTreatment`):
/// - Super Admin (1), Admin (2), Doctor (3), Admin Staff (role 4, category 1):
///   full create, map, edit, delete, book workflow.
/// - Non-Admin Staff / Patients / Cross-Branch visits:
///   read-only Visual 32-Tooth Chart + Treatment Summary view.
class PatientDiagnosisTreatmentTab extends StatefulWidget {
  const PatientDiagnosisTreatmentTab({
    required this.patientId,
    required this.patientName,
    this.globalPatientId,
    this.patientAge,
    this.onDataChanged,
    super.key,
  });

  final int patientId;
  final String patientName;
  final String? globalPatientId;
  final int? patientAge;
  final VoidCallback? onDataChanged;

  @override
  State<PatientDiagnosisTreatmentTab> createState() =>
      _PatientDiagnosisTreatmentTabState();
}

class _PatientDiagnosisTreatmentTabState
    extends State<PatientDiagnosisTreatmentTab> {
  final TreatmentWorkflowService _service = TreatmentWorkflowService();
  final AuthController _auth = Get.find<AuthController>();

  bool _loading = true;
  bool _submitting = false;
  bool _isSameBranch = true;
  int _stage = 2; // 0 = Diagnosis, 1 = Map Plans, 2 = Summary & Book

  TreatmentCatalog? _catalog;
  List<TreatmentMappingEntry> _mappings = [];
  String? _error;

  // Draft Diagnosis & Mapping State
  final Set<int> _selectedGeneralIds = <int>{};
  final Map<String, List<DiagnosisOption>> _selectedToothConditions = {};
  final Map<String, ToothClinicalRecord> _clinicalRecords = {};
  Set<String> _selectedToothIds = {};
  List<DraftDiagnosisItem> _draftItems = [];
  String _activeTooth = '16';
  bool _showReadOnlyChart = false;

  bool get _isPediatric => (widget.patientAge ?? 99) <= 6;

  bool get _canEdit =>
      ClinicalAccessPolicy.canManageClinicalTreatment(_auth) && _isSameBranch;

  @override
  void initState() {
    super.initState();
    _activeTooth = _isPediatric ? '55' : '16';
    _stage = _canEdit ? 0 : 2;
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _service.fetchCatalog(),
        _service.fetchPatientMappings(
          patientId: widget.patientId,
          globalPatientId: widget.globalPatientId,
        ),
      ]);
      if (!mounted) return;
      final catalog = results[0] as TreatmentCatalog;
      final mappingResult = results[1] as PatientMappingFetchResult;
      setState(() {
        _catalog = catalog;
        _mappings = mappingResult.entries;
        _isSameBranch = mappingResult.isSameBranch;
        if (!_canEdit) _stage = 2;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, List<TreatmentMappingEntry>> get _mappedByTooth {
    final map = <String, List<TreatmentMappingEntry>>{};
    for (final entry in _mappings) {
      if (entry.type == 'tooth' && entry.tooth.isNotEmpty) {
        map.putIfAbsent(entry.tooth, () => []).add(entry);
      }
    }
    return map;
  }

  void _rebuildDraftItemsFromSelection() {
    final catalog = _catalog;
    if (catalog == null) return;
    final previousByKey = {for (final d in _draftItems) d.uniqueKey: d};
    final next = <DraftDiagnosisItem>[];

    for (final diag in catalog.generalDiagnoses) {
      if (!_selectedGeneralIds.contains(diag.id)) continue;
      final draft = DraftDiagnosisItem(type: 'general', problem: diag);
      final prev = previousByKey[draft.uniqueKey];
      next.add(prev ?? draft);
    }

    _selectedToothConditions.forEach((tooth, list) {
      for (final diag in list) {
        final draft = DraftDiagnosisItem(
          type: 'tooth',
          problem: diag,
          tooth: tooth,
          clinicalChart: _clinicalRecords[tooth],
        );
        final prev = previousByKey[draft.uniqueKey];
        next.add(
          prev != null
              ? prev.copyWith(clinicalChart: _clinicalRecords[tooth])
              : draft,
        );
      }
    });

    _draftItems = next;
  }

  void _toggleGeneralDiagnosis(DiagnosisOption diag) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      if (_selectedGeneralIds.contains(diag.id)) {
        _selectedGeneralIds.remove(diag.id);
      } else {
        _selectedGeneralIds.add(diag.id);
      }
      _rebuildDraftItemsFromSelection();
    });
  }

  void _toggleToothDiagnosis(String tooth, DiagnosisOption diag) {
    setState(() {
      final list = _selectedToothConditions.putIfAbsent(tooth, () => []);
      final idx = list.indexWhere((d) => d.id == diag.id);
      if (idx >= 0) {
        list.removeAt(idx);
        if (list.isEmpty) _selectedToothConditions.remove(tooth);
      } else {
        list.add(diag);
      }
      _rebuildDraftItemsFromSelection();
    });
  }

  Future<void> _openTreatmentMapperForDraft(int index) async {
    final catalog = _catalog;
    if (catalog == null) return;
    final current = _draftItems[index];
    final result = await _TreatmentCascadingPickerSheet.show(
      context,
      catalog: catalog,
      diagnosisId: current.problem.id,
      title: current.type == 'tooth'
          ? 'Tooth #${current.tooth} • ${current.problem.name}'
          : 'General • ${current.problem.name}',
      initialPlanIds: current.plans.map((e) => e.id).toList(),
      initialProcedureIds: current.procedures.map((e) => e.id).toList(),
      initialMethodIds: current.methods.map((e) => e.id).toList(),
    );
    if (result == null) return;
    setState(() {
      _draftItems[index] = current.copyWith(
        plans: result.plans,
        procedures: result.procedures,
        methods: result.methods,
      );
    });
  }

  Future<void> _submitAllDraftMappings() async {
    if (_draftItems.isEmpty) {
      Get.snackbar('Nothing Selected', 'Select at least one diagnosis first.');
      return;
    }
    final mapped = _draftItems.where((d) => d.isMapped).toList();
    if (mapped.isEmpty) {
      Get.snackbar(
        'Map Treatment Plans',
        'Please tap "Map Treatment" on at least one diagnosis item.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await _service.storeTreatmentMappings(
        patientId: widget.patientId,
        doctorId: _auth.isDoctor ? _auth.currentUser?.id : null,
        items: mapped,
      );
      unawaited(HapticFeedback.mediumImpact());
      setState(() {
        _selectedGeneralIds.clear();
        _selectedToothConditions.clear();
        _selectedToothIds.clear();
        _draftItems = [];
        _stage = 2;
      });
      await _loadAll();
      widget.onDataChanged?.call();
      Get.snackbar(
        'Treatment Plan Saved',
        '${mapped.length} treatment item(s) added to Summary.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppTheme.successColor,
        colorText: Colors.white,
      );
    } catch (e) {
      Get.snackbar(
        'Save Failed',
        '$e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _bookMappingEntry(TreatmentMappingEntry entry) async {
    final booked = await TreatmentBookingSheet.show(
      context,
      patientId: widget.patientId,
      patientName: widget.patientName,
      treatmentId: entry.treatmentId,
      serviceId: entry.id,
      treatmentLabel: entry.methodSummary.isNotEmpty
          ? '${entry.problemName} - ${entry.methodSummary}'
          : entry.problemName,
      tooth: entry.tooth,
      initialDoctorId:
          entry.doctorId ?? (_auth.isDoctor ? _auth.currentUser?.id : null),
    );
    if (booked == true) {
      await _loadAll();
      widget.onDataChanged?.call();
    }
  }

  Future<void> _editMappingEntry(TreatmentMappingEntry entry) async {
    final catalog = _catalog;
    if (catalog == null) return;
    final initialPlanIds = <int>[];
    final rawPlans = entry.rawPatientTreatment['items'];
    if (rawPlans is List) {
      for (final p in rawPlans.whereType<Map>()) {
        final id = int.tryParse('${p['id'] ?? ''}');
        if (id != null) initialPlanIds.add(id);
      }
    }
    final initialProcIds = <int>[];
    final rawProcs = entry.rawPatientTreatment['itemsP'];
    if (rawProcs is List) {
      for (final p in rawProcs.whereType<Map>()) {
        final id = int.tryParse('${p['id'] ?? ''}');
        if (id != null) initialProcIds.add(id);
      }
    }

    final result = await _TreatmentCascadingPickerSheet.show(
      context,
      catalog: catalog,
      diagnosisId: entry.problemId ?? 0,
      title: entry.type == 'tooth'
          ? 'Edit Tooth #${entry.tooth} • ${entry.problemName}'
          : 'Edit ${entry.problemName}',
      initialPlanIds: initialPlanIds,
      initialProcedureIds: initialProcIds,
      initialMethodIds: entry.methods.map((m) => m.id).toList(),
    );
    if (result == null) return;

    setState(() => _submitting = true);
    try {
      final updatedPayload = Map<String, dynamic>.from(
        entry.rawPatientTreatment,
      );
      updatedPayload['items'] = [
        for (var i = 0; i < result.plans.length; i++)
          result.plans[i].toMappedJson(i),
      ];
      updatedPayload['itemsP'] = [
        for (var i = 0; i < result.procedures.length; i++)
          result.procedures[i].toMappedJson(i),
      ];
      updatedPayload['itemsPr'] = [
        for (var i = 0; i < result.methods.length; i++)
          result.methods[i].toMappedJson(i),
      ];
      updatedPayload['discountPrice'] = result.totalPrice;

      await _service.updateTreatmentMapping(
        id: entry.id,
        patientId: widget.patientId,
        doctorId: entry.doctorId,
        status: entry.status,
        updatedPatientTreatment: updatedPayload,
      );
      unawaited(HapticFeedback.mediumImpact());
      await _loadAll();
      widget.onDataChanged?.call();
      Get.snackbar('Updated', 'Treatment plan updated.');
    } catch (e) {
      Get.snackbar(
        'Update Failed',
        ApiServices.friendlyError(
          e,
          fallback: 'Could not update treatment plan.',
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _deleteMappingEntry(TreatmentMappingEntry entry) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Treatment Plan?'),
        content: Text(
          'Delete "${entry.problemName}" (${entry.treatmentId}) from this patient\'s plan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _submitting = true);
    try {
      await _service.deleteTreatmentMapping(entry.id);
      unawaited(HapticFeedback.mediumImpact());
      await _loadAll();
      widget.onDataChanged?.call();
      Get.snackbar('Deleted', 'Treatment entry removed.');
    } catch (e) {
      Get.snackbar(
        'Delete Failed',
        ApiServices.friendlyError(
          e,
          fallback: 'Could not delete treatment entry.',
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _loadAll, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
        children: [
          if (!_isSameBranch)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.warningColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.warningColor.withValues(alpha: 0.45),
                  ),
                ),
                child: const Text(
                  'Cross-Branch Record (Read-Only View)',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.warningColor,
                  ),
                ),
              ),
            ),

          if (_canEdit) ...[
            _buildStageSwitcher(context),
            const SizedBox(height: 12),
          ],

          if (_canEdit && _stage == 0) _buildDiagnosisStage(context),
          if (_canEdit && _stage == 1) _buildPlanMappingStage(context),
          if (!_canEdit || _stage == 2) _buildSummaryStage(context),
        ],
      ),
    );
  }

  Widget _buildStageSwitcher(BuildContext context) {
    return SegmentedButton<int>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: 0,
          icon: const Icon(Icons.biotech_outlined, size: 16),
          label: Text(
            '1. Diagnosis${_draftItems.isNotEmpty ? ' (${_draftItems.length})' : ''}',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        ButtonSegment(
          value: 1,
          icon: const Icon(Icons.account_tree_outlined, size: 16),
          label: Text(
            '2. Plan${_draftItems.isNotEmpty ? ' (${_draftItems.where((d) => d.isMapped).length}/${_draftItems.length})' : ''}',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        ButtonSegment(
          value: 2,
          icon: const Icon(Icons.list_alt_rounded, size: 16),
          label: Text(
            '3. Summary (${_mappings.length})',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
      selected: {_stage},
      onSelectionChanged: (set) {
        unawaited(HapticFeedback.selectionClick());
        setState(() => _stage = set.first);
      },
    );
  }

  Widget _buildDiagnosisStage(BuildContext context) {
    final catalog = _catalog;
    if (catalog == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (catalog.generalDiagnoses.isNotEmpty) ...[
          const HospitalSectionHeader(title: 'General Dentistry Findings'),
          const SizedBox(height: 8),
          Builder(
            builder: (context) {
              final theme = Theme.of(context);
              final scheme = theme.colorScheme;
              final pureDark =
                  theme.scaffoldBackgroundColor ==
                  AppTheme.pureDarkBackgroundColor;
              final cardColor = pureDark
                  ? AppTheme.pureDarkSurfaceColor
                  : scheme.surface;
              final borderColor = pureDark
                  ? AppTheme.pureDarkBorderColor
                  : scheme.outlineVariant;

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: catalog.generalDiagnoses.map((diag) {
                    final selected = _selectedGeneralIds.contains(diag.id);
                    return FilterChip(
                      selected: selected,
                      showCheckmark: false,
                      backgroundColor: pureDark
                          ? AppTheme.pureDarkContainerHigh
                          : scheme.surface,
                      selectedColor: scheme.primary.withValues(alpha: 0.14),
                      side: BorderSide(
                        color: selected ? scheme.primary : borderColor,
                      ),
                      label: Text(
                        diag.name,
                        style: const TextStyle(fontSize: 12),
                      ),
                      onSelected: (_) => _toggleGeneralDiagnosis(diag),
                    );
                  }).toList(),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
        ],

        const HospitalSectionHeader(
          title:
              'Tooth-Specific Odontogram (32-Tooth Clinical / Graphic / Table)',
        ),
        const SizedBox(height: 8),
        ToothChartWidget(
          isPediatric: _isPediatric,
          selectedTooth: _activeTooth,
          selectedTeeth: _selectedToothIds,
          clinicalRecords: _clinicalRecords,
          selectedConditionsByTooth: _selectedToothConditions,
          toothDiagnoses: catalog.toothSpecificDiagnoses,
          mappedTreatmentsByTooth: _mappedByTooth,
          onToothSelected: (t) => setState(() => _activeTooth = t),
          onSelectedTeethChanged: (teeth) {
            setState(() {
              final removed = _selectedToothIds.difference(teeth);
              _selectedToothIds = Set<String>.from(teeth);
              for (final tooth in removed) {
                _selectedToothConditions.remove(tooth);
                _clinicalRecords.remove(tooth);
              }
              _rebuildDraftItemsFromSelection();
            });
          },
          onClinicalRecordChanged: (tooth, rec) {
            setState(() {
              _clinicalRecords[tooth] = rec;
              _rebuildDraftItemsFromSelection();
            });
          },
          onToggleToothCondition: _toggleToothDiagnosis,
        ),

        if (_draftItems.isNotEmpty) ...[
          const SizedBox(height: 16),
          Builder(
            builder: (context) {
              final theme = Theme.of(context);
              final scheme = theme.colorScheme;
              final pureDark =
                  theme.scaffoldBackgroundColor ==
                  AppTheme.pureDarkBackgroundColor;
              final borderColor = pureDark
                  ? AppTheme.pureDarkBorderColor
                  : scheme.primary.withValues(alpha: 0.25);

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: pureDark
                      ? AppTheme.pureDarkSurfaceColor
                      : scheme.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Selected Diagnoses (${_draftItems.length})',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _draftItems.map((item) {
                        final label = item.type == 'tooth'
                            ? 'Tooth #${item.tooth}: ${item.problem.name}'
                            : 'General: ${item.problem.name}';
                        return InputChip(
                          label: Text(
                            label,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onDeleted: () {
                            if (item.type == 'general') {
                              _toggleGeneralDiagnosis(item.problem);
                            } else {
                              _toggleToothDiagnosis(item.tooth, item.problem);
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => setState(() => _stage = 1),
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: const Text('Proceed to Treatment Plan Mapping'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildPlanMappingStage(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_draftItems.isEmpty) {
      return Column(
        children: [
          HospitalEmptyState(
            icon: Icons.account_tree_outlined,
            title: 'No diagnoses selected yet',
            subtitle: _selectedToothIds.isEmpty
                ? 'Select findings in Stage 1 Diagnosis before mapping treatment plans.'
                : 'Selected teeth: ${_selectedToothIds.map((tooth) => '#$tooth').join(', ')}. Choose a diagnosis for the active tooth.',
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => setState(() => _stage = 0),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: const Text('Select Findings in Diagnosis'),
          ),
        ],
      );
    }

    final theme = Theme.of(context);
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final totalEstimate = _draftItems.fold<double>(
      0,
      (sum, item) => sum + item.totalPrice,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _draftItems.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    HospitalStatusBadge(
                      label: _draftItems[i].type == 'tooth'
                          ? 'Tooth #${_draftItems[i].tooth}'
                          : 'General',
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _draftItems[i].problem.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      '₹${_draftItems[i].totalPrice.round()}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
                if (_draftItems[i].isMapped) ...[
                  const SizedBox(height: 8),
                  if (_draftItems[i].plans.isNotEmpty)
                    Text(
                      'Plan: ${_draftItems[i].plans.map((p) => p.name).join(', ')}',
                      style: theme.textTheme.bodySmall,
                    ),
                  if (_draftItems[i].procedures.isNotEmpty)
                    Text(
                      'Procedure: ${_draftItems[i].procedures.map((p) => p.name).join(', ')}',
                      style: theme.textTheme.bodySmall,
                    ),
                  if (_draftItems[i].methods.isNotEmpty)
                    Text(
                      'Methods: ${_draftItems[i].methods.map((m) => '${m.name} (₹${m.price.round()})').join(', ')}',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => _openTreatmentMapperForDraft(i),
                    icon: Icon(
                      _draftItems[i].isMapped
                          ? Icons.edit_outlined
                          : Icons.add_link_rounded,
                      size: 16,
                    ),
                    label: Text(
                      _draftItems[i].isMapped
                          ? 'Edit Mapping'
                          : 'Map Plan / Method',
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Estimated Total: ₹${totalEstimate.round()}',
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            FilledButton.icon(
              onPressed: _submitting ? null : _submitAllDraftMappings,
              icon: _submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: const Text('Save Treatment Plans'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryStage(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_canEdit || _showReadOnlyChart) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: HospitalSectionHeader(
                  title: 'Dental Odontogram Overview',
                ),
              ),
              if (_canEdit)
                TextButton(
                  onPressed: () => setState(() => _showReadOnlyChart = false),
                  child: const Text('Hide Chart'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ToothChartWidget(
            isPediatric: _isPediatric,
            readOnly: true,
            mappedTreatmentsByTooth: _mappedByTooth,
          ),
          const SizedBox(height: 14),
        ] else ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: HospitalSectionHeader(title: 'Treatment Plan Summary'),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _showReadOnlyChart = true),
                icon: const Icon(Icons.biotech_outlined, size: 16),
                label: const Text('View Chart'),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],

        if (_mappings.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 20),
            child: HospitalEmptyState(
              icon: Icons.medical_information_outlined,
              title: 'No mapped treatment plans yet.',
              subtitle: 'Diagnosed conditions and mapped procedures appear here ready for booking.',
            ),
          )
        else
          ..._mappings.map((entry) {
            final theme = Theme.of(context);
            final isDark = theme.brightness == Brightness.dark;
            final pureDark =
                theme.scaffoldBackgroundColor ==
                AppTheme.pureDarkBackgroundColor;
            final cardColor = pureDark
                ? AppTheme.pureDarkSurfaceColor
                : scheme.surface;
            final borderColor = pureDark
                ? AppTheme.pureDarkBorderColor
                : scheme.outlineVariant;
            final statusLabel = entry.status.isNotEmpty
                ? entry.status.capitalizeFirst!
                : 'Waiting';
            final toothTag = entry.type == 'tooth' && entry.tooth.isNotEmpty
                ? 'Tooth #${entry.tooth}'
                : 'General';
            final summaryLine = entry.methodSummary.isNotEmpty
                ? entry.methodSummary
                : (entry.procedureNames.isNotEmpty
                      ? entry.procedureNames.join(', ')
                      : entry.planNames.join(', '));
            final chevronBg = pureDark
                ? AppTheme.pureDarkContainerHigh
                : scheme.surfaceContainerHighest.withValues(
                    alpha: isDark ? 0.45 : 0.55,
                  );
            final feeDisplay =
                '${_auth.currencySymbol}${entry.totalPrice.round()}';

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => HospitalDetailSheet.show(
                    context,
                    title: entry.problemName,
                    subtitle:
                        '$toothTag${entry.treatmentId.isNotEmpty ? ' • ${entry.treatmentId}' : ''}',
                    badge: statusLabel,
                    icon: Icons.medical_information_outlined,
                    fields: [
                      if (entry.treatmentId.isNotEmpty)
                        HospitalDetailField(
                          label: 'Plan ID',
                          value: entry.treatmentId,
                          icon: Icons.tag_rounded,
                        ),
                      HospitalDetailField(
                        label: 'Area / Tooth',
                        value: toothTag,
                        icon: Icons.medical_services_outlined,
                      ),
                      if (entry.planNames.isNotEmpty)
                        HospitalDetailField(
                          label: 'Plan',
                          value: entry.planNames.join(', '),
                          icon: Icons.account_tree_outlined,
                        ),
                      if (entry.procedureNames.isNotEmpty)
                        HospitalDetailField(
                          label: 'Procedure',
                          value: entry.procedureNames.join(', '),
                          icon: Icons.healing_outlined,
                        ),
                      if (entry.methodSummary.isNotEmpty)
                        HospitalDetailField(
                          label: 'Methods',
                          value: entry.methodSummary,
                          icon: Icons.build_outlined,
                        ),
                      HospitalDetailField(
                        label: 'Estimated Cost',
                        value: feeDisplay,
                        icon: Icons.payments_outlined,
                      ),
                    ],
                    actions: [
                      if (!_canEdit && _auth.isPatient && !entry.isBooked)
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            unawaited(HapticFeedback.selectionClick());
                            _bookMappingEntry(entry);
                          },
                          icon: const Icon(Icons.calendar_month_rounded),
                          label: const Text('Book Visit'),
                        ),
                      if (_canEdit && !entry.isBooked)
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            _bookMappingEntry(entry);
                          },
                          icon: const Icon(Icons.event_available_rounded),
                          label: const Text('Book Appointment'),
                        ),
                    ],
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(
                                  alpha: pureDark ? 0.16 : 0.08,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: scheme.primary.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Icon(
                                entry.type == 'tooth'
                                    ? Icons.medical_information_outlined
                                    : Icons.health_and_safety_outlined,
                                color: scheme.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      HospitalStatusBadge(label: statusLabel),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          toothTag,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    entry.problemName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    summaryLine.isNotEmpty
                                        ? '$summaryLine • $feeDisplay'
                                        : feeDisplay,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: chevronBg,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        if (_canEdit ||
                            (_auth.isPatient && !entry.isBooked)) ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (_canEdit && !entry.isBooked) ...[
                                IconButton(
                                  tooltip: 'Edit Mapping',
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 19,
                                  ),
                                  onPressed: _submitting
                                      ? null
                                      : () => _editMappingEntry(entry),
                                ),
                                IconButton(
                                  tooltip: 'Delete Mapping',
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 19,
                                    color: scheme.error,
                                  ),
                                  onPressed: _submitting
                                      ? null
                                      : () => _deleteMappingEntry(entry),
                                ),
                                const SizedBox(width: 4),
                                FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: _submitting
                                      ? null
                                      : () => _bookMappingEntry(entry),
                                  icon: const Icon(
                                    Icons.event_available_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Book'),
                                ),
                              ] else if (_auth.isPatient &&
                                  !entry.isBooked) ...[
                                FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () {
                                    unawaited(HapticFeedback.selectionClick());
                                    _bookMappingEntry(entry);
                                  },
                                  icon: const Icon(
                                    Icons.calendar_month_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Book Visit'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _CascadingSelectionResult {
  const _CascadingSelectionResult({
    required this.plans,
    required this.procedures,
    required this.methods,
  });

  final List<TreatmentPlanOption> plans;
  final List<TreatmentProcedureOption> procedures;
  final List<TreatmentMethodOption> methods;

  double get totalPrice => methods.fold<double>(0, (s, m) => s + m.price);
}

class _TreatmentCascadingPickerSheet extends StatefulWidget {
  const _TreatmentCascadingPickerSheet({
    required this.catalog,
    required this.diagnosisId,
    required this.title,
    required this.initialPlanIds,
    required this.initialProcedureIds,
    required this.initialMethodIds,
  });

  final TreatmentCatalog catalog;
  final int diagnosisId;
  final String title;
  final List<int> initialPlanIds;
  final List<int> initialProcedureIds;
  final List<int> initialMethodIds;

  static Future<_CascadingSelectionResult?> show(
    BuildContext context, {
    required TreatmentCatalog catalog,
    required int diagnosisId,
    required String title,
    List<int> initialPlanIds = const [],
    List<int> initialProcedureIds = const [],
    List<int> initialMethodIds = const [],
  }) {
    return showModalBottomSheet<_CascadingSelectionResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _TreatmentCascadingPickerSheet(
        catalog: catalog,
        diagnosisId: diagnosisId,
        title: title,
        initialPlanIds: initialPlanIds,
        initialProcedureIds: initialProcedureIds,
        initialMethodIds: initialMethodIds,
      ),
    );
  }

  @override
  State<_TreatmentCascadingPickerSheet> createState() =>
      _TreatmentCascadingPickerSheetState();
}

class _TreatmentCascadingPickerSheetState
    extends State<_TreatmentCascadingPickerSheet> {
  late Set<int> _selectedPlanIds;
  late Set<int> _selectedProcedureIds;
  late Set<int> _selectedMethodIds;

  @override
  void initState() {
    super.initState();
    _selectedPlanIds = widget.initialPlanIds.toSet();
    _selectedProcedureIds = widget.initialProcedureIds.toSet();
    _selectedMethodIds = widget.initialMethodIds.toSet();
  }

  @override
  Widget build(BuildContext context) {
    final availablePlans = widget.catalog.plansForDiagnosis(widget.diagnosisId);
    final availableProcedures = widget.catalog.proceduresForPlans(
      _selectedPlanIds.toList(),
    );
    final availableMethods = widget.catalog.methodsForProcedures(
      _selectedProcedureIds.toList(),
    );

    final selectedMethods = availableMethods
        .where((m) => _selectedMethodIds.contains(m.id))
        .toList();
    final total = selectedMethods.fold<double>(0, (s, m) => s + m.price);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),

              Text(
                '1. Select Treatment Plan(s)',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: availablePlans.map((plan) {
                  final selected = _selectedPlanIds.contains(plan.id);
                  return FilterChip(
                    selected: selected,
                    label: Text(plan.name),
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          _selectedPlanIds.add(plan.id);
                        } else {
                          _selectedPlanIds.remove(plan.id);
                          final validProcs = widget.catalog
                              .proceduresForPlans(_selectedPlanIds.toList())
                              .map((e) => e.id)
                              .toSet();
                          _selectedProcedureIds.retainAll(validProcs);
                          final validMethods = widget.catalog
                              .methodsForProcedures(
                                _selectedProcedureIds.toList(),
                              )
                              .map((e) => e.id)
                              .toSet();
                          _selectedMethodIds.retainAll(validMethods);
                        }
                      });
                    },
                  );
                }).toList(),
              ),

              if (availableProcedures.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  '2. Select Procedure(s)',
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: availableProcedures.map((proc) {
                    final selected = _selectedProcedureIds.contains(proc.id);
                    return FilterChip(
                      selected: selected,
                      label: Text(proc.name),
                      onSelected: (v) {
                        setState(() {
                          if (v) {
                            _selectedProcedureIds.add(proc.id);
                          } else {
                            _selectedProcedureIds.remove(proc.id);
                            final validMethods = widget.catalog
                                .methodsForProcedures(
                                  _selectedProcedureIds.toList(),
                                )
                                .map((e) => e.id)
                                .toSet();
                            _selectedMethodIds.retainAll(validMethods);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],

              if (availableMethods.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  '3. Select Method(s) & Cost',
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: availableMethods.map((method) {
                    final selected = _selectedMethodIds.contains(method.id);
                    return FilterChip(
                      selected: selected,
                      label: Text('${method.name} (₹${method.price.round()})'),
                      onSelected: (v) {
                        setState(() {
                          if (v) {
                            _selectedMethodIds.add(method.id);
                          } else {
                            _selectedMethodIds.remove(method.id);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],

              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total: ₹${total.round()}',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  FilledButton.icon(
                    onPressed: _selectedPlanIds.isEmpty
                        ? null
                        : () {
                            Navigator.of(context).pop(
                              _CascadingSelectionResult(
                                plans: availablePlans
                                    .where(
                                      (p) => _selectedPlanIds.contains(p.id),
                                    )
                                    .toList(),
                                procedures: availableProcedures
                                    .where(
                                      (p) =>
                                          _selectedProcedureIds.contains(p.id),
                                    )
                                    .toList(),
                                methods: selectedMethods,
                              ),
                            );
                          },
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Apply'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
