import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart' as dio;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/dio_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/treatment_formatter.dart';
import 'hospital_ui.dart';

/// Reusable Medical Reports browser, uploader, and viewer matching
/// `witte-frontend/src/views/patient/medicalreport.jsx`.
class MedicalReportsSection extends StatefulWidget {
  const MedicalReportsSection({
    super.key,
    required this.patientId,
    this.canUpload = true,
    this.canDelete = true,
    this.onCountChanged,
  });

  final int patientId;
  final bool canUpload;
  final bool canDelete;
  final ValueChanged<int>? onCountChanged;

  @override
  State<MedicalReportsSection> createState() => _MedicalReportsSectionState();
}

class _MedicalReportsSectionState extends State<MedicalReportsSection> {
  final ApiServices _api = Get.find<ApiServices>();
  final ImagePicker _imagePicker = ImagePicker();

  bool _loading = true;
  int? _selectedCategoryId;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _reports = [];

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    if (widget.patientId <= 0) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        _safeGet(ApiEndpoints.getMedicalCategories),
        _safePost(ApiEndpoints.getPatientMedicalReport, {
          'patient_id': widget.patientId,
        }),
      ]);

      final rawCats = _extractList(results[0]);
      final rawReps = _extractList(results[1]);

      if (mounted) {
        setState(() {
          _categories = rawCats;
          _reports = rawReps;
        });
        widget.onCountChanged?.call(rawReps.length);
      }
    } catch (_) {
      // Graceful fallback
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<dynamic> _safeGet(String path) async {
    try {
      final res = await _api.get(path);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _safePost(String path, Map<String, dynamic> body) async {
    try {
      final res = await _api.post(path, data: body);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>> _extractList(dynamic raw) {
    if (raw is Map && raw['data'] is List) {
      return (raw['data'] as List)
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
    }
    if (raw is List) {
      return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    return const [];
  }

  String _resolveDocumentUrl(String rawPath) {
    final p = rawPath.trim();
    if (p.isEmpty) return '';
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    final origin = Uri.parse(ApiEndpoints.baseUrl).origin;
    final normalized = p.startsWith('/') ? p : '/$p';
    return '$origin$normalized';
  }

  bool _isImagePath(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif');
  }

  Future<void> _openUploadSheet() async {
    var chosenCatId =
        _selectedCategoryId ??
        (_categories.isNotEmpty
            ? int.tryParse('${_categories.first['id'] ?? ''}')
            : null);
    String? pickedFilePath;
    String? pickedFileName;
    final descCtrl = TextEditingController();
    var uploading = false;

    final hostTheme = Theme.of(context);
    final pureDark =
        hostTheme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final uploaded = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : hostTheme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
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
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: hostTheme.colorScheme.primary.withValues(
                          alpha: 0.14,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.upload_file_rounded,
                        color: hostTheme.colorScheme.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Upload Medical Report',
                            style: Theme.of(ctx).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            'Attach a lab test, scan, or document to this patient profile.',
                            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_categories.isNotEmpty)
                  DropdownButtonFormField<int>(
                    initialValue: chosenCatId,
                    decoration: const InputDecoration(
                      labelText: 'Report Category *',
                    ),
                    items: _categories
                        .map(
                          (c) => DropdownMenuItem<int>(
                            value: int.tryParse('${c['id'] ?? 0}') ?? 0,
                            child: Text((c['name'] ?? 'Category').toString()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setModalState(() => chosenCatId = v),
                  )
                else
                  Text(
                    'No report categories found. Default category will be used if available.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                final img = await _imagePicker.pickImage(
                                  source: ImageSource.gallery,
                                  imageQuality: 85,
                                );
                                if (img != null) {
                                  setModalState(() {
                                    pickedFilePath = img.path;
                                    pickedFileName = img.name;
                                  });
                                }
                              },
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Photo / Scan'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                final files = await FilePicker.pickFiles(
                                  type: FileType.custom,
                                  allowedExtensions: [
                                    'pdf',
                                    'png',
                                    'jpg',
                                    'jpeg',
                                    'doc',
                                    'docx',
                                  ],
                                );
                                final file = files.firstOrNull;
                                if (file != null && file.path != null) {
                                  setModalState(() {
                                    pickedFilePath = file.path;
                                    pickedFileName = file.name;
                                  });
                                }
                              },
                        icon: const Icon(Icons.attach_file_rounded),
                        label: const Text('PDF / File'),
                      ),
                    ),
                  ],
                ),
                if (pickedFileName != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.insert_drive_file_rounded,
                          size: 18,
                          color: AppTheme.primaryColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            pickedFileName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Report Description / Notes',
                    hintText: 'e.g. OPG Panoramic X-Ray, Blood Sugar Report',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: uploading
                      ? null
                      : () async {
                          if (pickedFilePath == null) {
                            Get.snackbar(
                              'File Required',
                              'Please choose an image or PDF report file.',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                            return;
                          }
                          if (chosenCatId == null || chosenCatId == 0) {
                            Get.snackbar(
                              'Category Required',
                              'Please select a medical report category.',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                            return;
                          }
                          setModalState(() => uploading = true);
                          try {
                            final form = dio.FormData.fromMap({
                              'category_id': chosenCatId,
                              'patient_id': widget.patientId,
                              'medical_document': descCtrl.text.trim(),
                              'document': await dio.MultipartFile.fromFile(
                                pickedFilePath!,
                                filename: pickedFileName,
                              ),
                            });
                            final res = await _api.post(
                              ApiEndpoints.savePatientMedicalReport,
                              data: form,
                            );
                            final ok =
                                res.data is Map && res.data['status'] == true;
                            if (ok && ctx.mounted) {
                              Navigator.of(ctx).pop(true);
                            } else {
                              Get.snackbar(
                                'Upload Failed',
                                ApiServices.extractErrorMessage(res.data),
                                snackPosition: SnackPosition.BOTTOM,
                              );
                            }
                          } catch (e) {
                            Get.snackbar(
                              'Upload Error',
                              '$e',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                          } finally {
                            if (ctx.mounted) {
                              setModalState(() => uploading = false);
                            }
                          }
                        },
                  icon: uploading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.cloud_upload_rounded),
                  label: Text(uploading ? 'Uploading...' : 'Upload Report'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (uploaded == true) {
      await _loadReports();
      Get.snackbar(
        'Uploaded',
        'Medical report saved to patient profile.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppTheme.successColor,
        colorText: Colors.white,
      );
    }
  }

  Future<void> _deleteReport(Map<String, dynamic> report) async {
    final reportId = report['id'];
    if (reportId == null) return;

    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Delete Report?'),
        content: const Text(
          'This medical report will be permanently removed from the patient profile.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorColor),
            onPressed: () => Get.back(result: true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final res = await _api.delete(
        ApiEndpoints.deletePatientMedicalReport,
        data: {'id': reportId.toString()},
      );
      if (res.data is Map && res.data['status'] == true) {
        await _loadReports();
        Get.snackbar(
          'Deleted',
          'Medical report removed.',
          snackPosition: SnackPosition.BOTTOM,
        );
      } else {
        Get.snackbar(
          'Delete Failed',
          ApiServices.extractErrorMessage(res.data),
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Delete Failed',
        ApiServices.friendlyError(
          e,
          fallback: 'Could not delete medical report.',
        ),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _openReportViewer(Map<String, dynamic> report) async {
    final docPath = (report['document'] ?? '').toString();
    final url = _resolveDocumentUrl(docPath);
    if (url.isEmpty) {
      Get.snackbar(
        'Unavailable',
        'No downloadable file is attached to this report.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    if (_isImagePath(url)) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final pureDark =
          theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
      final dialogColor = pureDark
          ? AppTheme.pureDarkSurfaceColor
          : scheme.surface;
      final borderColor = pureDark
          ? AppTheme.pureDarkBorderColor
          : scheme.outlineVariant;

      await showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: dialogColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppBar(
                automaticallyImplyLeading: false,
                backgroundColor: dialogColor,
                foregroundColor: scheme.onSurface,
                surfaceTintColor: Colors.transparent,
                titleSpacing: 16,
                title: Text(
                  (report['category_name'] ?? 'Medical Report').toString(),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(1),
                  child: Divider(height: 1, thickness: 1, color: borderColor),
                ),
                actions: [
                  IconButton(
                    tooltip: 'Open in Browser',
                    icon: const Icon(Icons.open_in_new_rounded),
                    onPressed: () => launchUrl(
                      Uri.parse(url),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              InteractiveViewer(
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                  placeholder: (_, __) => const Padding(
                    padding: EdgeInsets.all(40),
                    child: CircularProgressIndicator(),
                  ),
                  errorWidget: (_, __, ___) => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Icon(Icons.broken_image_outlined, size: 48),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        Get.snackbar(
          'Cannot Open File',
          url,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final filtered = _reports.where((r) {
      if (_selectedCategoryId == null) return true;
      return int.tryParse('${r['category_id'] ?? ''}') == _selectedCategoryId;
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadReports,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.canUpload)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _openUploadSheet,
              icon: const Icon(Icons.upload_file_rounded),
              label: const Text('Upload Medical Report'),
            ),
          if (_categories.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('All (${_reports.length})'),
                      selected: _selectedCategoryId == null,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      backgroundColor: cardColor,
                      selectedColor: scheme.primary.withValues(
                        alpha: pureDark ? 0.22 : 0.14,
                      ),
                      labelStyle: TextStyle(
                        color: _selectedCategoryId == null
                            ? scheme.primary
                            : scheme.onSurface,
                        fontWeight: _selectedCategoryId == null
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontSize: 12.5,
                      ),
                      side: BorderSide(
                        color: _selectedCategoryId == null
                            ? scheme.primary
                            : borderColor,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedCategoryId = null),
                    ),
                  ),
                  ..._categories.map((cat) {
                    final cid = int.tryParse('${cat['id'] ?? 0}') ?? 0;
                    final count = _reports
                        .where(
                          (r) =>
                              int.tryParse('${r['category_id'] ?? ''}') == cid,
                        )
                        .length;
                    final selected = _selectedCategoryId == cid;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${cat['name'] ?? 'Type'} ($count)'),
                        selected: selected,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        backgroundColor: cardColor,
                        selectedColor: scheme.primary.withValues(
                          alpha: pureDark ? 0.22 : 0.14,
                        ),
                        labelStyle: TextStyle(
                          color: selected ? scheme.primary : scheme.onSurface,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          fontSize: 12.5,
                        ),
                        side: BorderSide(
                          color: selected ? scheme.primary : borderColor,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onSelected: (_) =>
                            setState(() => _selectedCategoryId = cid),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            const HospitalEmptyState(
              icon: Icons.folder_copy_outlined,
              title: 'No medical reports found',
              subtitle:
                  'Uploaded X-rays, lab reports, and scanned documents will appear here.',
            )
          else
            ...filtered.map((r) {
              final docUrl = _resolveDocumentUrl(
                (r['document'] ?? '').toString(),
              );
              final isImg = _isImagePath(docUrl);
              final category = (r['category_name'] ?? 'Report').toString();
              final note = (r['medical_document'] ?? '').toString().trim();
              final date = formatAppointmentDate(r['created_at']);
              final isDark = theme.brightness == Brightness.dark;
              final chevronBg = pureDark
                  ? AppTheme.pureDarkContainerHigh
                  : scheme.surfaceContainerHighest.withValues(
                      alpha: isDark ? 0.45 : 0.55,
                    );

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openReportViewer(r),
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          if (isImg && docUrl.isNotEmpty)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(13),
                              child: CachedNetworkImage(
                                imageUrl: docUrl,
                                width: 50,
                                height: 54,
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) => Container(
                                  width: 50,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: scheme.primary.withValues(
                                      alpha: pureDark ? 0.16 : 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(
                                      color: scheme.primary.withValues(
                                        alpha: 0.2,
                                      ),
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.description_outlined,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                            )
                          else
                            Container(
                              width: 50,
                              height: 54,
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(
                                  alpha: pureDark ? 0.16 : 0.08,
                                ),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: scheme.primary.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Icon(
                                Icons.picture_as_pdf_rounded,
                                color: scheme.primary,
                              ),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                HospitalStatusBadge(
                                  label: category,
                                  color: scheme.primary,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  note.isNotEmpty ? note : category,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                if (date.isNotEmpty && date != '-') ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    date,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (widget.canDelete) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              tooltip: 'Delete Report',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppTheme.errorColor,
                                size: 20,
                              ),
                              onPressed: () => _deleteReport(r),
                            ),
                          ],
                          const SizedBox(width: 6),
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
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
