import 'dart:async' show unawaited;
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart' hide FormData, MultipartFile;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../shared/widgets/hospital_ui.dart';

bool _isPureDarkSheet(BuildContext context) {
  final theme = Theme.of(context);
  return (Get.isRegistered<ThemeController>() &&
          Get.find<ThemeController>().isPureDark) ||
      theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
}

class LabCaseAttachmentsSheet {
  static Future<void> showAttachments(
    BuildContext context, {
    required Map<String, dynamic> labCase,
    bool readOnly = false,
  }) {
    final pureDark = _isPureDarkSheet(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          _LabAttachmentsContent(labCase: labCase, readOnly: readOnly),
    );
  }

  static Future<void> showPartners(BuildContext context) {
    final pureDark = _isPureDarkSheet(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _LabPartnersContent(),
    );
  }
}

class _LabAttachmentsContent extends StatefulWidget {
  const _LabAttachmentsContent({required this.labCase, required this.readOnly});
  final Map<String, dynamic> labCase;
  final bool readOnly;

  @override
  State<_LabAttachmentsContent> createState() => _LabAttachmentsContentState();
}

class _LabAttachmentsContentState extends State<_LabAttachmentsContent> {
  final ApiServices _api = Get.find<ApiServices>();
  bool _loading = true;
  bool _uploading = false;
  dynamic _downloadingId;
  List<Map<String, dynamic>> _attachments = [];
  List<Map<String, dynamic>> _updates = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final id = widget.labCase['id'];
      final res = await _api.get(
        '${ApiEndpoints.labCasesAttachments}/$id/attachments',
      );
      final body = res.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final d = body['data'] as Map;
        _attachments = ((d['attachments'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        _updates = ((d['updates'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      // ignore
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAndUpload() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'stl',
        'ply',
        'obj',
        'dcm',
        'pdf',
        'jpg',
        'jpeg',
        'png',
      ],
    );
    if (files.isEmpty || files.first.path == null) return;
    setState(() => _uploading = true);
    try {
      final f = files.first;
      final ext = (f.extension ?? '').toLowerCase();
      final fileType = ['stl', 'ply', 'obj'].contains(ext)
          ? ext
          : ext == 'pdf'
          ? 'prescription'
          : ['jpg', 'jpeg', 'png', 'webp'].contains(ext)
          ? 'shade_photo'
          : 'other';
      final res = await _api.post(
        '${ApiEndpoints.labCasesAttachments}/${widget.labCase['id']}/attachments',
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(f.path!, filename: f.name),
          'file_type': fileType,
          'notes': 'Uploaded via Mobile App (Both Arches)',
        }),
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        unawaited(_load());
      } else {
        Get.snackbar(
          'Upload Failed',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Unable to upload'}',
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _download(Map<String, dynamic> att) async {
    final attId = att['id'];
    setState(() => _downloadingId = attId);
    try {
      final dir = await getTemporaryDirectory();
      final fileName = (att['file_name'] ?? 'scan_$attId.stl').toString();
      final res = await _api.get(
        '${ApiEndpoints.labPortalAttachments}/$attId/download',
        options: Options(responseType: ResponseType.bytes),
      );
      if (res.data is List<int>) {
        final f = File('${dir.path}/$fileName');
        await f.writeAsBytes(res.data as List<int>);
        await SharePlus.instance.share(
          ShareParams(files: [XFile(f.path)], text: fileName),
        );
      }
    } catch (e) {
      Get.snackbar(
        'Download Failed',
        'Unable to download attachment: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  ({IconData icon, Color accent}) _fileVisual(
    String fileType,
    ColorScheme scheme,
  ) {
    final lower = fileType.toLowerCase();
    if (lower == 'stl' || lower == 'ply' || lower == 'obj' || lower == 'dcm') {
      return (icon: Icons.view_in_ar_rounded, accent: scheme.primary);
    }
    if (lower == 'prescription' || lower == 'pdf') {
      return (icon: Icons.picture_as_pdf_rounded, accent: AppTheme.tealAccent);
    }
    if (lower == 'shade_photo') {
      return (
        icon: Icons.photo_camera_outlined,
        accent: AppTheme.warningColor,
      );
    }
    return (icon: Icons.insert_drive_file_rounded, accent: scheme.secondary);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDarkSheet(context);
    final sheetBg = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerLowest;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final code =
        (widget.labCase['caseCode'] ?? widget.labCase['case_code'] ?? '')
            .toString()
            .trim();
    final patientName =
        (widget.labCase['patientName'] ?? widget.labCase['patient_name'] ?? '')
            .toString()
            .trim();

    return FractionallySizedBox(
      heightFactor: 0.88,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          // Pinned modal header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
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
                  ),
                  child: Icon(
                    Icons.view_in_ar_rounded,
                    color: scheme.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '3D Scans & Lab Timeline',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        [
                          if (code.isNotEmpty) 'Case $code',
                          if (patientName.isNotEmpty) patientName,
                          '.STL / .PLY / PDF',
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: cardColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 0.8, color: borderColor),
          // Scrollable content with pull-to-refresh
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    color: scheme.primary,
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _SheetStatTile(
                                icon: Icons.view_in_ar_rounded,
                                label: 'Scans & Files',
                                value: '${_attachments.length}',
                                accent: scheme.primary,
                                cardColor: cardColor,
                                borderColor: borderColor,
                                isDark: isDark,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SheetStatTile(
                                icon: Icons.sync_rounded,
                                label: 'Portal Updates',
                                value: '${_updates.length}',
                                accent: AppTheme.tealAccent,
                                cardColor: cardColor,
                                borderColor: borderColor,
                                isDark: isDark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        HospitalSectionHeader(
                          title: 'Attached Scans & Files (${_attachments.length})',
                          subtitle: '3D meshes, digital Rx & shade photos',
                        ),
                        const SizedBox(height: 10),
                        if (_attachments.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 28,
                            ),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                            child: const HospitalEmptyState(
                              icon: Icons.view_in_ar_outlined,
                              title: 'No 3D scans attached yet',
                              subtitle:
                                  'Uploaded .STL, .PLY, .OBJ scans, and digital lab attachments appear here.',
                            ),
                          )
                        else
                          for (var i = 0; i < _attachments.length; i++) ...[
                            _buildAttachmentCard(
                              context,
                              att: _attachments[i],
                              cardColor: cardColor,
                              borderColor: borderColor,
                              isDark: isDark,
                            ),
                            if (i < _attachments.length - 1)
                              const SizedBox(height: 10),
                          ],
                        if (_updates.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          HospitalSectionHeader(
                            title:
                                'Two-Way Portal Updates (${_updates.length})',
                            subtitle: 'Real-time updates from external lab portal',
                          ),
                          const SizedBox(height: 10),
                          for (var i = 0; i < _updates.length; i++) ...[
                            _buildUpdateCard(
                              context,
                              update: _updates[i],
                              cardColor: cardColor,
                              borderColor: borderColor,
                              isDark: isDark,
                            ),
                            if (i < _updates.length - 1)
                              const SizedBox(height: 8),
                          ],
                        ],
                      ],
                    ),
                  ),
          ),
          if (!widget.readOnly)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: BoxDecoration(
                  color: sheetBg,
                  border: Border(top: BorderSide(color: borderColor)),
                ),
                child: FilledButton.icon(
                  onPressed: _uploading ? null : _pickAndUpload,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _uploading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.upload_file_rounded, size: 19),
                  label: Text(
                    _uploading
                        ? 'Uploading 3D Scan...'
                        : 'Attach 3D Scan / File',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAttachmentCard(
    BuildContext context, {
    required Map<String, dynamic> att,
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fileType = (att['file_type'] ?? 'stl').toString();
    final visual = _fileVisual(fileType, scheme);
    final isDownloading = _downloadingId != null && _downloadingId == att['id'];
    final notes = (att['notes'] ?? '').toString().trim();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: visual.accent.withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(visual.icon, color: visual.accent, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (att['file_name'] ?? 'Attachment').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    HospitalStatusBadge(
                      label: fileType.toUpperCase(),
                      color: visual.accent,
                    ),
                    if (notes.isNotEmpty)
                      Text(
                        notes,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Download & Share',
            style: IconButton.styleFrom(
              backgroundColor: scheme.primary.withValues(
                alpha: isDark ? 0.18 : 0.1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            icon: isDownloading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  )
                : Icon(
                    Icons.download_rounded,
                    color: scheme.primary,
                    size: 20,
                  ),
            onPressed: isDownloading
                ? null
                : () {
                    HapticUtils.selection();
                    _download(att);
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildUpdateCard(
    BuildContext context, {
    required Map<String, dynamic> update,
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stage = (update['stage'] ?? '').toString().trim();
    final qc = (update['qc_status'] ?? '').toString().trim();
    final tracking = (update['tracking_number'] ?? '').toString().trim();
    final comment = (update['comment'] ?? '').toString().trim();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTheme.tealAccent.withValues(
                alpha: isDark ? 0.18 : 0.12,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.sync_rounded,
              size: 18,
              color: AppTheme.tealAccent,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        (update['partner_name'] ?? 'External Lab').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (stage.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      HospitalStatusBadge(label: stage),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (comment.isNotEmpty) comment,
                    if (qc.isNotEmpty) 'QC: $qc',
                    if (tracking.isNotEmpty) 'Tracking: $tracking',
                  ].join(' • '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetStatTile extends StatelessWidget {
  const _SheetStatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    required this.cardColor,
    required this.borderColor,
    required this.isDark,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final Color cardColor;
  final Color borderColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LabPartnersContent extends StatefulWidget {
  const _LabPartnersContent();

  @override
  State<_LabPartnersContent> createState() => _LabPartnersContentState();
}

class _LabPartnersContentState extends State<_LabPartnersContent> {
  final ApiServices _api = Get.find<ApiServices>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  List<Map<String, dynamic>> _partners = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get(ApiEndpoints.labPartners);
      if (res.data is Map && res.data['data'] is List) {
        _partners = (res.data['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createPartner() async {
    if (_nameCtrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final res = await _api.post(
        ApiEndpoints.labPartners,
        data: {
          'name': _nameCtrl.text.trim(),
          'contact_person': _nameCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        _nameCtrl.clear();
        _phoneCtrl.clear();
        HapticUtils.medium();
        unawaited(_load());
      } else {
        Get.snackbar(
          'Lab Partner',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Unable to add partner'}',
        );
      }
    } catch (_) {
      Get.snackbar('Lab Partner', 'Failed to add external lab partner.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDarkSheet(context);
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerLowest;
    final fieldFill = pureDark ? AppTheme.pureDarkBackgroundColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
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
                    ),
                    child: Icon(
                      Icons.link_rounded,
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
                          'External Lab Partners & Portals',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Manage partner labs & share portal links',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 0.8, color: borderColor),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _nameCtrl,
                            decoration: InputDecoration(
                              labelText: 'Lab Name *',
                              isDense: true,
                              filled: true,
                              fillColor: fieldFill,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: borderColor),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: borderColor),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                              labelText: 'Phone',
                              isDense: true,
                              filled: true,
                              fillColor: fieldFill,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: borderColor),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: borderColor),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _saving ? null : _createPartner,
                      icon: const Icon(Icons.add_link_rounded, size: 18),
                      label: Text(_saving ? 'Adding...' : 'Add Lab Partner'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _partners.isEmpty
                  ? const HospitalEmptyState(
                      icon: Icons.biotech_outlined,
                      title: 'No external lab partners yet',
                      subtitle:
                          'Add a partner above to generate a secure external lab portal link.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: _partners.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, idx) {
                        final p = _partners[idx];
                        final token = (p['portal_token'] ?? '').toString();
                        final phone = (p['phone'] ?? '').toString().trim();
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(
                                    alpha: isDark ? 0.18 : 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.biotech_rounded,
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
                                      (p['name'] ?? 'Lab').toString(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      phone.isNotEmpty
                                          ? '$phone • /lab-portal/$token'
                                          : '/lab-portal/$token',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontSize: 11.5,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: 'Copy Portal Link',
                                style: IconButton.styleFrom(
                                  backgroundColor: scheme.primary.withValues(
                                    alpha: isDark ? 0.18 : 0.1,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                ),
                                icon: Icon(
                                  Icons.copy_rounded,
                                  color: scheme.primary,
                                  size: 19,
                                ),
                                onPressed: () {
                                  HapticUtils.selection();
                                  Clipboard.setData(
                                    ClipboardData(
                                      text:
                                          'https://witte.macincode.com/lab-portal/$token',
                                    ),
                                  );
                                  Get.snackbar(
                                    'Copied',
                                    'External lab portal URL copied.',
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
