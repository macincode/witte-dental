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
import '../../../../core/services/dio_service.dart';
import '../../../../core/utils/haptic_utils.dart';

class LabCaseAttachmentsSheet {
  static Future<void> showAttachments(
    BuildContext context, {
    required Map<String, dynamic> labCase,
    bool readOnly = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          _LabAttachmentsContent(labCase: labCase, readOnly: readOnly),
    );
  }

  static Future<void> showPartners(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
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
    final dir = await getTemporaryDirectory();
    final fileName = (att['file_name'] ?? 'scan_${att['id']}.stl').toString();
    final res = await _api.get(
      '${ApiEndpoints.labPortalAttachments}/${att['id']}/download',
      options: Options(responseType: ResponseType.bytes),
    );
    if (res.data is List<int>) {
      final f = File('${dir.path}/$fileName');
      await f.writeAsBytes(res.data as List<int>);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(f.path)], text: fileName),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final code =
        (widget.labCase['caseCode'] ?? widget.labCase['case_code'] ?? '')
            .toString();

    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.view_in_ar_rounded),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '3D Scans (.STL/.PLY) & Timeline — $code',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                if (!widget.readOnly)
                  FilledButton.tonalIcon(
                    onPressed: _uploading ? null : _pickAndUpload,
                    icon: const Icon(Icons.upload_file_rounded, size: 16),
                    label: Text(_uploading ? 'Uploading...' : 'Attach Scan'),
                  ),
              ],
            ),
            const Divider(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      children: [
                        if (_attachments.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: Text('No 3D scans or files attached yet.'),
                            ),
                          )
                        else
                          ..._attachments.map(
                            (a) => Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: const CircleAvatar(
                                  child: Icon(Icons.insert_drive_file_rounded),
                                ),
                                title: Text(
                                  (a['file_name'] ?? 'Attachment').toString(),
                                ),
                                subtitle: Text(
                                  '${(a['file_type'] ?? 'stl').toString().toUpperCase()}${(a['notes'] ?? '').toString().isNotEmpty ? ' • ${a['notes']}' : ''}',
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.download_rounded),
                                  onPressed: () => _download(a),
                                ),
                              ),
                            ),
                          ),
                        if (_updates.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Two-Way Portal Updates (${_updates.length})',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          ..._updates.map(
                            (u) => ListTile(
                              dense: true,
                              leading: const Icon(Icons.sync_rounded, size: 18),
                              title: Text(
                                '${u['partner_name'] ?? 'External Lab'} (${u['stage'] ?? ''})${(u['qc_status'] ?? '').toString().isNotEmpty ? ' • QC: ${u['qc_status']}' : ''}',
                              ),
                              subtitle: Text(
                                '${u['comment'] ?? ''}${(u['tracking_number'] ?? '').toString().isNotEmpty ? ' • Tracking: ${u['tracking_number']}' : ''}',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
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
    return FractionallySizedBox(
      heightFactor: 0.8,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'External Dental Lab Partners & Portal Links',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'Lab Name *'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _phoneCtrl,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saving ? null : _createPartner,
                  child: const Text('Add'),
                ),
              ],
            ),
            const Divider(height: 20),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: _partners.length,
                      itemBuilder: (_, idx) {
                        final p = _partners[idx];
                        final token = (p['portal_token'] ?? '').toString();
                        return Card(
                          child: ListTile(
                            title: Text((p['name'] ?? 'Lab').toString()),
                            subtitle: Text('/lab-portal/$token'),
                            trailing: IconButton(
                              icon: const Icon(Icons.copy_rounded),
                              onPressed: () {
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
