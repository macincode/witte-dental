import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../auth/presentation/controllers/auth_controller.dart';

/// Shared bottom-sheet modal allowing a patient (Role 5) to update their
/// Address, Profession, Emergency Contact, Relationship, and Alt Contact.
class PatientProfileEditSheet {
  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> initialProfile,
    ValueChanged<Map<String, dynamic>>? onSaved,
  }) {
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
    final scheme = Theme.of(context).colorScheme;

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: pureDark
          ? AppTheme.pureDarkSurfaceColor
          : scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _PatientProfileEditForm(
          initialProfile: initialProfile,
          onSaved: onSaved,
        ),
      ),
    );
  }
}

class _PatientProfileEditForm extends StatefulWidget {
  const _PatientProfileEditForm({required this.initialProfile, this.onSaved});

  final Map<String, dynamic> initialProfile;
  final ValueChanged<Map<String, dynamic>>? onSaved;

  @override
  State<_PatientProfileEditForm> createState() =>
      _PatientProfileEditFormState();
}

class _PatientProfileEditFormState extends State<_PatientProfileEditForm> {
  final _formKey = GlobalKey<FormState>();
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  late final TextEditingController _addressCtrl;
  late final TextEditingController _professionCtrl;
  late final TextEditingController _emergencyContactCtrl;
  late final TextEditingController _relationshipCtrl;
  late final TextEditingController _altContactCtrl;
  bool _saving = false;

  String _clean(dynamic v) {
    final s = (v ?? '').toString().trim();
    return (s == 'null' || s == '-') ? '' : s;
  }

  @override
  void initState() {
    super.initState();
    final p = widget.initialProfile;
    _addressCtrl = TextEditingController(text: _clean(p['address']));
    _professionCtrl = TextEditingController(text: _clean(p['profession']));
    _emergencyContactCtrl = TextEditingController(
      text: _clean(p['primary_contact_name']),
    );
    _relationshipCtrl = TextEditingController(text: _clean(p['relationship']));
    _altContactCtrl = TextEditingController(text: _clean(p['contact_mobile']));
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _professionCtrl.dispose();
    _emergencyContactCtrl.dispose();
    _relationshipCtrl.dispose();
    _altContactCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final p = widget.initialProfile;
    final selected = _auth.selectedMember ?? const <String, dynamic>{};
    final user = _auth.currentUser;
    final targetId =
        p['id'] ??
        selected['id'] ??
        p['global_patient_id'] ??
        user?.globalPatientId ??
        user?.id;

    setState(() => _saving = true);
    try {
      final payload = <String, dynamic>{
        'id': targetId,
        'is_member': true,
        if (_clean(p['first_name'] ?? user?.name).isNotEmpty)
          'first_name': _clean(p['first_name'] ?? user?.name),
        if (_clean(p['surname']).isNotEmpty) 'surname': _clean(p['surname']),
        if (_clean(p['email'] ?? user?.email).isNotEmpty)
          'email': _clean(p['email'] ?? user?.email),
        if (_clean(p['phone'] ?? user?.phone).isNotEmpty)
          'phone': _clean(p['phone'] ?? user?.phone),
        if (_clean(p['dob']).isNotEmpty) 'dob': _clean(p['dob']),
        if (_clean(p['age']).isNotEmpty) 'age': _clean(p['age']),
        if (_clean(p['gender']).isNotEmpty) 'gender': _clean(p['gender']),
        'address': _addressCtrl.text.trim(),
        'profession': _professionCtrl.text.trim(),
        'primary_contact_name': _emergencyContactCtrl.text.trim(),
        'relationship': _relationshipCtrl.text.trim(),
        'contact_mobile': _altContactCtrl.text.trim(),
      };

      final res = await _api.post(ApiEndpoints.patientProfile, data: payload);
      final body = res.data;
      final ok =
          res.statusCode != null &&
          res.statusCode! < 300 &&
          !(body is Map && body['status'] == false);

      if (!ok) {
        Get.snackbar(
          'Update Failed',
          ApiServices.extractErrorMessage(body),
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }

      var serverRecord = <String, dynamic>{};
      if (body is Map) {
        final rawData = body['data'];
        if (rawData is Map) {
          serverRecord = Map<String, dynamic>.from(rawData);
        } else if (rawData is List &&
            rawData.isNotEmpty &&
            rawData.first is Map) {
          serverRecord = Map<String, dynamic>.from(rawData.first as Map);
        }
      }

      final merged = <String, dynamic>{
        ...selected,
        ...p,
        'address': payload['address'],
        'profession': payload['profession'],
        'primary_contact_name': payload['primary_contact_name'],
        'relationship': payload['relationship'],
        'contact_mobile': payload['contact_mobile'],
        ...serverRecord,
      };

      await _auth.selectPatientMember(merged);
      widget.onSaved?.call(merged);

      if (mounted) {
        Navigator.of(context).pop();
        Get.snackbar(
          'Saved',
          'Your personal & emergency contact details have been updated.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to update profile: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Form(
          key: _formKey,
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
                        alpha: pureDark ? 0.22 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.contact_phone_outlined,
                      size: 19,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Profile & Emergency Info',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'Update personal and emergency contact details',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'PERSONAL DETAILS',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _professionCtrl,
                decoration: const InputDecoration(
                  labelText: 'Profession',
                  hintText: 'Occupation / Profession',
                  prefixIcon: Icon(Icons.work_outline_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Residential Address',
                  hintText: 'Enter full residential address',
                  prefixIcon: Icon(Icons.home_outlined),
                ),
              ),
              const SizedBox(height: 16),
              Divider(height: 1, color: borderColor.withValues(alpha: 0.7)),
              const SizedBox(height: 16),
              Text(
                'EMERGENCY CONTACT',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _emergencyContactCtrl,
                decoration: const InputDecoration(
                  labelText: 'Emergency Contact Name',
                  hintText: 'Relative or emergency contact name',
                  prefixIcon: Icon(Icons.contact_emergency_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _relationshipCtrl,
                decoration: const InputDecoration(
                  labelText: 'Relationship',
                  hintText: 'e.g. Spouse, Parent, Sibling',
                  prefixIcon: Icon(Icons.people_outline_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _altContactCtrl,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                decoration: const InputDecoration(
                  labelText: 'Alt Contact',
                  hintText: '10-digit alternate mobile number',
                  prefixIcon: Icon(Icons.phone_outlined),
                  counterText: '',
                ),
                validator: (val) {
                  final s = (val ?? '').trim();
                  if (s.isNotEmpty && !RegExp(r'^\d{10}$').hasMatch(s)) {
                    return 'Alt Contact must be exactly 10 digits.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _saving
                    ? null
                    : () {
                        HapticUtils.medium();
                        _save();
                      },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined, size: 18),
                label: Text(
                  _saving ? 'Saving...' : 'Save Details',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
