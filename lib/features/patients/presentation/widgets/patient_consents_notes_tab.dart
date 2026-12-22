import 'dart:convert';
import 'dart:ui' as ui;

import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../shared/widgets/hospital_ui.dart';

class PatientConsentsNotesTab extends StatefulWidget {
  const PatientConsentsNotesTab({
    super.key,
    required this.patientId,
    required this.patientName,
    this.canSignNotes = false,
    this.canCaptureConsent = true,
  });

  final dynamic patientId;
  final String patientName;
  final bool canSignNotes;
  final bool canCaptureConsent;

  @override
  State<PatientConsentsNotesTab> createState() =>
      _PatientConsentsNotesTabState();
}

class _PatientConsentsNotesTabState extends State<PatientConsentsNotesTab> {
  final ApiServices _api = Get.find<ApiServices>();
  bool _loading = true;
  List<Map<String, dynamic>> _templates = [];
  List<Map<String, dynamic>> _consents = [];
  List<Map<String, dynamic>> _notes = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final pid = widget.patientId?.toString() ?? '';
    try {
      final results = await Future.wait<dynamic>([
        _api.get(
          ApiEndpoints.consentTemplates,
          options: Options(extra: const {'suppressErrorPage': true}),
        ),
        _api.get(
          ApiEndpoints.patientConsents,
          queryParameters: {'patient_id': pid},
          options: Options(extra: const {'suppressErrorPage': true}),
        ),
        _api.get(
          ApiEndpoints.patientClinicalNotes,
          queryParameters: {'patient_id': pid},
          options: Options(extra: const {'suppressErrorPage': true}),
        ),
      ]);

      if (!mounted) return;
      setState(() {
        _templates = _listFrom(results[0].data);
        _consents = _listFrom(results[1].data);
        _notes = _listFrom(results[2].data);
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> _listFrom(dynamic body) {
    if (body is Map && body['data'] is List) {
      return (body['data'] as List)
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
    }
    return [];
  }

  Future<void> _openSignConsentSheet() async {
    final titleCtrl = TextEditingController(
      text: _templates.isNotEmpty ? '${_templates.first['title']}' : '',
    );
    final bodyCtrl = TextEditingController(
      text: _templates.isNotEmpty ? '${_templates.first['body_html']}' : '',
    );
    final signerCtrl = TextEditingController(text: widget.patientName);
    var templateId = _templates.isNotEmpty
        ? int.tryParse('${_templates.first['id']}')
        : null;
    var signerRole = 'patient';
    final strokes = <List<Offset>>[];
    var saving = false;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            6,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(
                          alpha: pureDark ? 0.2 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.draw_rounded,
                        color: scheme.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Capture Digital Consent Signature',
                        style: Theme.of(ctx).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_templates.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: templateId,
                    decoration: const InputDecoration(
                      labelText: 'Procedure Consent Template',
                      border: OutlineInputBorder(),
                    ),
                    items: _templates
                        .map(
                          (t) => DropdownMenuItem<int?>(
                            value: int.tryParse('${t['id']}'),
                            child: Text(
                              '${t['title']}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      final match = _templates.firstWhereOrNull(
                        (t) => int.tryParse('${t['id']}') == val,
                      );
                      setSheetState(() {
                        templateId = val;
                        if (match != null) {
                          titleCtrl.text = '${match['title'] ?? ''}';
                          bodyCtrl.text = '${match['body_html'] ?? ''}';
                        }
                      });
                    },
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Procedure Title *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bodyCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Consent Statement *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: signerCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Signer Name *',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: signerRole,
                        decoration: const InputDecoration(
                          labelText: 'Role',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'patient',
                            child: Text('Patient'),
                          ),
                          DropdownMenuItem(
                            value: 'guardian',
                            child: Text('Guardian'),
                          ),
                        ],
                        onChanged: (v) =>
                            setSheetState(() => signerRole = v ?? 'patient'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Sign Below *',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextButton(
                      onPressed: () => setSheetState(strokes.clear),
                      child: const Text('Clear Pad'),
                    ),
                  ],
                ),
                Container(
                  height: 140,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade400),
                  ),
                  child: GestureDetector(
                    onPanStart: (d) {
                      setSheetState(() {
                        strokes.add([d.localPosition]);
                      });
                    },
                    onPanUpdate: (d) {
                      setSheetState(() {
                        if (strokes.isNotEmpty) {
                          strokes.last.add(d.localPosition);
                        }
                      });
                    },
                    child: CustomPaint(
                      painter: _SignaturePainter(strokes),
                      size: const Size(double.infinity, 140),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().isEmpty ||
                              signerCtrl.text.trim().isEmpty ||
                              strokes.isEmpty) {
                            Get.snackbar(
                              'Missing Info',
                              'Title, signer name, and signature are required.',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                            return;
                          }
                          setSheetState(() => saving = true);
                          try {
                            final pngBase64 = await _renderSignatureBase64(
                              strokes,
                              const Size(360, 140),
                            );
                            final res = await _api.post(
                              ApiEndpoints.signPatientConsent,
                              data: {
                                'patient_id': widget.patientId,
                                'template_id': templateId,
                                'procedure_title': titleCtrl.text.trim(),
                                'body_snapshot': bodyCtrl.text.trim(),
                                'signer_name': signerCtrl.text.trim(),
                                'signer_role': signerRole,
                                'signature_data':
                                    'data:image/png;base64,$pngBase64',
                              },
                            );
                            if (res.statusCode != null &&
                                res.statusCode! < 300) {
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              await _loadAll();
                              Get.snackbar(
                                'Saved',
                                'Digital consent signed and archived.',
                                snackPosition: SnackPosition.BOTTOM,
                              );
                            }
                          } finally {
                            setSheetState(() => saving = false);
                          }
                        },
                  child: Text(saving ? 'Archiving...' : 'Sign & Archive'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<String> _renderSignatureBase64(
    List<List<Offset>> strokes,
    Size size,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final bgPaint = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    final paint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      if (stroke.length < 2) continue;
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, paint);
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return base64Encode(byteData!.buffer.asUint8List());
  }

  Future<void> _signNote(int summaryId) async {
    final res = await _api.post(
      ApiEndpoints.signClinicalNote,
      data: {'summary_id': summaryId},
    );
    if (res.statusCode != null && res.statusCode! < 300) {
      await _loadAll();
      Get.snackbar(
        'Signed & Locked',
        'Clinical note signed and locked.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _addAddendum(int summaryId) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Append Clinical Addendum'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Write timestamped clinical addendum...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              final res = await _api.post(
                ApiEndpoints.addClinicalNoteAddendum,
                data: {
                  'summary_id': summaryId,
                  'addendum_text': ctrl.text.trim(),
                },
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
              if (res.statusCode != null && res.statusCode! < 300) {
                await _loadAll();
              }
            },
            child: const Text('Append'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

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
    final mutedSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.45 : 0.55,
          );

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: HospitalSectionHeader(
                  title: 'Digital Consents (${_consents.length})',
                  subtitle: 'Signed procedure consent forms',
                ),
              ),
              if (widget.canCaptureConsent) ...[
                const SizedBox(width: 10),
                FilledButton.tonalIcon(
                  onPressed: () {
                    HapticUtils.light();
                    _openSignConsentSheet();
                  },
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.draw_rounded, size: 16),
                  label: const Text(
                    'New Consent',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (_consents.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: pureDark ? 0.16 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.verified_user_outlined,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No signed consent forms archived yet.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            ..._consents.map((c) {
              final title = '${c['procedure_title'] ?? 'Consent Form'}';
              final signer = '${c['signer_name'] ?? 'Patient'}';
              final role = '${c['signer_role'] ?? 'patient'}';
              final signedAt = '${c['signed_at'] ?? ''}';
              final bodySnapshot = '${c['body_snapshot'] ?? ''}'.trim();
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => HospitalDetailSheet.show(
                      context,
                      title: title,
                      subtitle: signedAt.isNotEmpty
                          ? 'Signed $signedAt'
                          : 'Archived digital consent',
                      badge: 'Signed',
                      icon: Icons.verified_outlined,
                      fields: [
                        HospitalDetailField(
                          label: 'Signed By',
                          value: '$signer ($role)',
                          icon: Icons.person_outline_rounded,
                        ),
                        if (signedAt.isNotEmpty)
                          HospitalDetailField(
                            label: 'Timestamp',
                            value: signedAt,
                            icon: Icons.schedule_rounded,
                          ),
                        if (bodySnapshot.isNotEmpty)
                          HospitalDetailField(
                            label: 'Consent Statement',
                            value: bodySnapshot,
                            icon: Icons.description_outlined,
                          ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 48,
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
                              Icons.verified_outlined,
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
                                    const HospitalStatusBadge(label: 'Signed'),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        role.capitalizeFirst ?? role,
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
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  signedAt.isNotEmpty
                                      ? '$signer • $signedAt'
                                      : signer,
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
                              color: mutedSurface,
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
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 18),
          HospitalSectionHeader(
            title: 'Clinical Notes & Addendums (${_notes.length})',
            subtitle: 'Visit summaries & 24h integrity lock',
          ),
          const SizedBox(height: 10),
          if (_notes.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: pureDark ? 0.16 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.notes_rounded, color: scheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No clinical visit notes recorded yet.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            ..._notes.map((n) {
              final locked = n['is_locked'] == true || n['is_locked'] == 1;
              final addendums = (n['addendums'] as List?) ?? [];
              final sid = int.tryParse('${n['id']}') ?? 0;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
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
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(
                              alpha: pureDark ? 0.16 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            locked
                                ? Icons.lock_rounded
                                : Icons.lock_open_rounded,
                            size: 16,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${n['appointment_code'] ?? '#AP'}${n['stage_name'] != null ? ' • ${n['stage_name']}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        HospitalStatusBadge(
                          label: locked ? 'Locked' : 'Editable',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    HospitalFormattedSummary(
                      rawSummary: '${n['summary'] ?? ''}',
                    ),
                    if (addendums.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: mutedSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: addendums
                              .map(
                                (a) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    'Addendum (${a['author_name']} • ${a['signed_at']}): ${a['addendum_text']}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                    if (widget.canSignNotes && sid > 0) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: locked
                            ? OutlinedButton.icon(
                                onPressed: () => _addAddendum(sid),
                                icon: const Icon(Icons.add, size: 16),
                                label: const Text('Add Addendum'),
                              )
                            : FilledButton.icon(
                                onPressed: () => _signNote(sid),
                                icon: const Icon(
                                  Icons.verified_rounded,
                                  size: 16,
                                ),
                                label: const Text('Sign & Lock'),
                              ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.strokes);

  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      if (stroke.length < 2) continue;
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
