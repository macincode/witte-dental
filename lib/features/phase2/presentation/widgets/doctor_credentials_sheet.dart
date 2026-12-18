import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide FormData, MultipartFile;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';

class DoctorCredentialsSheet {
  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> doctor,
    VoidCallback? onUpdated,
  }) {
    final theme = Theme.of(context);
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          _DoctorCredentialsContent(doctor: doctor, onUpdated: onUpdated),
    );
  }
}

class _DoctorCredentialsContent extends StatefulWidget {
  const _DoctorCredentialsContent({required this.doctor, this.onUpdated});
  final Map<String, dynamic> doctor;
  final VoidCallback? onUpdated;

  @override
  State<_DoctorCredentialsContent> createState() =>
      _DoctorCredentialsContentState();
}

class _DoctorCredentialsContentState extends State<_DoctorCredentialsContent> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _loading = true;
  bool _saving = false;
  List<Map<String, dynamic>> _credentials = [];

  final _licenseCtrl = TextEditingController();
  final _authorityCtrl = TextEditingController();
  String _credType = 'dental_council';
  DateTime _expiryDate = DateTime.now().add(const Duration(days: 365));
  PlatformFile? _pickedFile;

  @override
  void initState() {
    super.initState();
    _loadCreds();
  }

  @override
  void dispose() {
    _licenseCtrl.dispose();
    _authorityCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCreds() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get(
        ApiEndpoints.doctorCredentials,
        queryParameters: {'doctor_id': widget.doctor['id']},
      );
      final body = res.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final raw = (body['data'] as Map)['credentials'];
        if (raw is List) {
          _credentials = raw
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        }
      }
    } catch (_) {
      // Ignore quietly and show empty state
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addCredential() async {
    if (_licenseCtrl.text.trim().isEmpty) {
      Get.snackbar('Required', 'License number is required.');
      return;
    }
    setState(() => _saving = true);
    try {
      final map = <String, dynamic>{
        'doctor_id': widget.doctor['id'].toString(),
        'credential_type': _credType,
        'license_number': _licenseCtrl.text.trim(),
        'issuing_authority': _authorityCtrl.text.trim(),
        'expiry_date':
            '${_expiryDate.year}-${_expiryDate.month.toString().padLeft(2, '0')}-${_expiryDate.day.toString().padLeft(2, '0')}',
        'verification_status': 'verified',
      };
      if (_pickedFile?.path != null) {
        map['document'] = await MultipartFile.fromFile(
          _pickedFile!.path!,
          filename: _pickedFile!.name,
        );
      }
      final res = await _api.post(
        ApiEndpoints.doctorCredentials,
        data: FormData.fromMap(map),
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        _licenseCtrl.clear();
        _authorityCtrl.clear();
        _pickedFile = null;
        await _loadCreds();
        widget.onUpdated?.call();
      } else {
        Get.snackbar(
          'Error',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Failed to save credential'}',
        );
      }
    } catch (_) {
      Get.snackbar('Error', 'Unable to save credential.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleLock(Map<String, dynamic> cred) async {
    try {
      final next =
          !(cred['privilege_locked'] == true || cred['privilege_locked'] == 1);
      final res = await _api.put(
        '${ApiEndpoints.doctorCredentials}/${cred['id']}/lock',
        data: {
          'privilege_locked': next,
          'lock_reason': next ? 'Manual administrative hold' : '',
        },
      );
      if (res.data is Map && res.data['status'] == true) {
        HapticUtils.medium();
        await _loadCreds();
        widget.onUpdated?.call();
      } else {
        Get.snackbar(
          'Error',
          '${(res.data is Map ? res.data['message'] : null) ?? 'Unable to update privilege lock'}',
        );
      }
    } catch (_) {
      Get.snackbar('Error', 'Network error while updating privilege lock.');
    }
  }

  Future<void> _downloadDoc(Map<String, dynamic> cred) async {
    try {
      final id = cred['id'];
      final fileName = (cred['document_name'] ?? 'credential_$id.pdf')
          .toString();
      final dir = await getTemporaryDirectory();
      final target = '${dir.path}/$fileName';
      final res = await _api.get(
        '${ApiEndpoints.doctorCredentials}/attachment/$id',
        options: Options(responseType: ResponseType.bytes),
      );
      if (res.data is List<int>) {
        final f = File(target);
        await f.writeAsBytes(res.data as List<int>);
        await SharePlus.instance.share(
          ShareParams(files: [XFile(f.path)], text: fileName),
        );
      } else {
        Get.snackbar('Download', 'Unable to download certificate.');
      }
    } catch (_) {
      Get.snackbar('Download', 'Certificate download failed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerLowest;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final canManage = _auth.isSuperAdmin || _auth.isAdmin || _auth.isAdminStaff;
    final docName =
        (widget.doctor['name'] ??
                '${widget.doctor['first_name'] ?? ''} ${widget.doctor['surname'] ?? ''}')
            .toString()
            .trim();

    return FractionallySizedBox(
      heightFactor: 0.88,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.verified_user_rounded,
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
                        'Doctor Credentials',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Dr. $docName',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Divider(height: 20, color: borderColor),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      children: [
                        if (_credentials.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: HospitalEmptyState(
                              icon: Icons.verified_user_outlined,
                              title: 'No credentials uploaded yet',
                              subtitle:
                                  'Add dental council registrations, safety certs, or indemnity files.',
                            ),
                          )
                        else
                          ..._credentials.map((c) {
                            final locked =
                                c['privilege_locked'] == true ||
                                c['privilege_locked'] == 1;
                            final expired = c['is_expired'] == true;
                            final accent = locked || expired
                                ? AppTheme.errorColor
                                : AppTheme.successColor;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Material(
                                color: cardColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(color: borderColor),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: ListTile(
                                  leading: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      locked
                                          ? Icons.lock_rounded
                                          : Icons.shield_rounded,
                                      color: accent,
                                      size: 20,
                                    ),
                                  ),
                                  title: Text(
                                    '${c['credential_type'] ?? 'License'} • ${c['license_number'] ?? '-'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Authority: ${c['issuing_authority'] ?? '-'} • Exp: ${c['expiry_date'] ?? '-'}',
                                  ),
                                  trailing: Wrap(
                                    spacing: 4,
                                    children: [
                                      if ((c['document_path'] ?? '')
                                          .toString()
                                          .isNotEmpty)
                                        IconButton(
                                          tooltip: 'Download',
                                          icon: Icon(
                                            Icons.download_rounded,
                                            color: scheme.primary,
                                          ),
                                          onPressed: () {
                                            HapticUtils.selection();
                                            _downloadDoc(c);
                                          },
                                        ),
                                      if (canManage)
                                        IconButton(
                                          tooltip: locked
                                              ? 'Unlock Privileges'
                                              : 'Lock Privileges',
                                          icon: Icon(
                                            locked
                                                ? Icons.lock_open_rounded
                                                : Icons.lock_outline_rounded,
                                            color: locked
                                                ? AppTheme.successColor
                                                : AppTheme.errorColor,
                                          ),
                                          onPressed: () {
                                            HapticUtils.medium();
                                            _toggleLock(c);
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        if (canManage) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Add / Renew License',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: _credType,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Credential Type',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'dental_council',
                                child: Text('Dental Council Reg'),
                              ),
                              DropdownMenuItem(
                                value: 'malpractice',
                                child: Text('Indemnity / Malpractice'),
                              ),
                              DropdownMenuItem(
                                value: 'radiation_safety',
                                child: Text('Radiation Safety'),
                              ),
                              DropdownMenuItem(
                                value: 'specialty_board',
                                child: Text('Specialty Board'),
                              ),
                            ],
                            onChanged: (v) => setState(
                              () => _credType = v ?? 'dental_council',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _licenseCtrl,
                            decoration: const InputDecoration(
                              labelText: 'License / Reg Number *',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _authorityCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Issuing Authority',
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(46),
                                    side: BorderSide(color: borderColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () async {
                                    final d = await showDatePicker(
                                      context: context,
                                      initialDate: _expiryDate,
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime(2040),
                                    );
                                    if (d != null) {
                                      setState(() => _expiryDate = d);
                                    }
                                  },
                                  icon: const Icon(Icons.event, size: 16),
                                  label: Text(
                                    'Exp ${_expiryDate.year}-${_expiryDate.month.toString().padLeft(2, '0')}-${_expiryDate.day.toString().padLeft(2, '0')}',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(46),
                                    side: BorderSide(color: borderColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () async {
                                    final picked = await FilePicker.pickFiles(
                                      type: FileType.custom,
                                      allowedExtensions: const [
                                        'pdf',
                                        'jpg',
                                        'jpeg',
                                        'png',
                                      ],
                                    );
                                    if (picked.isNotEmpty) {
                                      setState(
                                        () => _pickedFile = picked.first,
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.attach_file, size: 16),
                                  label: Text(
                                    _pickedFile?.name ?? 'Certificate',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _saving ? null : _addCredential,
                            child: Text(
                              _saving ? 'Saving...' : 'Save Credential',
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
