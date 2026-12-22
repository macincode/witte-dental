import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/app_avatar.dart';

/// Shared bottom-sheet modal allowing a patient (Role 5) to update their
/// Profile photo, Personal Demographics, Address, Profession & Emergency Contact.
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

  late final TextEditingController _firstNameCtrl;
  late final TextEditingController _surnameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _dobCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _professionCtrl;
  late final TextEditingController _emergencyContactCtrl;
  late final TextEditingController _relationshipCtrl;
  late final TextEditingController _altContactCtrl;
  String? _selectedGender;
  Uint8List? _pickedImageBytes;
  String? _pickedImageBase64;
  bool _photoRemoved = false;
  bool _saving = false;

  String _clean(dynamic v) {
    final s = (v ?? '').toString().trim();
    return (s == 'null' || s == 'undefined' || s == '-') ? '' : s;
  }

  String? _normalizeGender(dynamic raw) {
    final v = _clean(raw).toLowerCase();
    if (v == 'male') return 'Male';
    if (v == 'female') return 'Female';
    if (v == 'other' || v == 'others') return 'Others';
    return null;
  }

  @override
  void initState() {
    super.initState();
    final p = widget.initialProfile;
    final user = _auth.currentUser;
    var firstName = _clean(p['first_name']);
    var surname = _clean(p['surname']);
    if (firstName.isEmpty) {
      final full = _clean(p['name'] ?? user?.name);
      if (full.isNotEmpty) {
        final parts = full.split(RegExp(r'\s+'));
        firstName = parts.first;
        if (surname.isEmpty && parts.length > 1) {
          surname = parts.sublist(1).join(' ');
        }
      }
    }

    _firstNameCtrl = TextEditingController(text: firstName);
    _surnameCtrl = TextEditingController(text: surname);
    _phoneCtrl = TextEditingController(text: _clean(p['phone'] ?? user?.phone));
    _emailCtrl = TextEditingController(text: _clean(p['email'] ?? user?.email));
    _dobCtrl = TextEditingController(text: _clean(p['dob']));
    final parsedDob = DateTime.tryParse(_dobCtrl.text.trim());
    final rawAge = _clean(p['age']);
    _ageCtrl = TextEditingController(
      text: rawAge.isNotEmpty
          ? rawAge
          : (parsedDob != null
                ? '${AppConstants.calculateAgeFromDob(parsedDob)}'
                : ''),
    );
    _selectedGender = _normalizeGender(p['gender']);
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
    _firstNameCtrl.dispose();
    _surnameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _dobCtrl.dispose();
    _ageCtrl.dispose();
    _addressCtrl.dispose();
    _professionCtrl.dispose();
    _emergencyContactCtrl.dispose();
    _relationshipCtrl.dispose();
    _altContactCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final initial = DateTime.tryParse(_dobCtrl.text.trim()) ?? DateTime(1995);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null && mounted) {
      final age = AppConstants.calculateAgeFromDob(picked);
      setState(() {
        _dobCtrl.text =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
        _ageCtrl.text = '$age';
      });
    }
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
      final existingImage = _clean(p['image'] ?? selected['image']);
      final parsedAge = int.tryParse(_ageCtrl.text.trim());
      final payload = <String, dynamic>{
        'id': targetId,
        'is_member': true,
        'first_name': _firstNameCtrl.text.trim(),
        'surname': _surnameCtrl.text.trim(),
        if (_emailCtrl.text.trim().isNotEmpty) 'email': _emailCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        if (_dobCtrl.text.trim().isNotEmpty) 'dob': _dobCtrl.text.trim(),
        if (parsedAge != null) 'age': parsedAge,
        if (_selectedGender != null && _selectedGender!.isNotEmpty)
          'gender': _selectedGender,
        'address': _addressCtrl.text.trim(),
        'profession': _professionCtrl.text.trim(),
        'primary_contact_name': _emergencyContactCtrl.text.trim(),
        'relationship': _relationshipCtrl.text.trim(),
        'contact_mobile': _altContactCtrl.text.trim(),
        if (_pickedImageBase64 != null)
          'image': _pickedImageBase64
        else if (!_photoRemoved && existingImage.isNotEmpty)
          'image': existingImage,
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
        'first_name': payload['first_name'],
        'surname': payload['surname'],
        if (payload.containsKey('email')) 'email': payload['email'],
        'phone': payload['phone'],
        if (payload.containsKey('dob')) 'dob': payload['dob'],
        if (payload.containsKey('age')) 'age': payload['age'],
        if (payload.containsKey('gender')) 'gender': payload['gender'],
        'address': payload['address'],
        'profession': payload['profession'],
        'primary_contact_name': payload['primary_contact_name'],
        'relationship': payload['relationship'],
        'contact_mobile': payload['contact_mobile'],
        if (_photoRemoved) 'image': '',
        ...serverRecord,
      };

      await _auth.updateCurrentUserProfile(merged);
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

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 20, 12),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: _saving
                        ? null
                        : () {
                            HapticUtils.light();
                            Navigator.of(context).pop();
                          },
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 4),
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
                          'Profile & Personal Info',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'Update photo, demographics & emergency contact',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: borderColor.withValues(alpha: 0.7)),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                child: ProfilePhotoPicker(
                  displayName:
                      '${_firstNameCtrl.text.trim()} ${_surnameCtrl.text.trim()}'
                          .trim(),
                  existingImageUrl: _clean(
                    widget.initialProfile['image'] ??
                        _auth.selectedMember?['image'] ??
                        _auth.currentUser?.image,
                  ),
                  pickedBytes: _pickedImageBytes,
                  removed: _photoRemoved,
                  onImagePicked: (bytes, b64) {
                    setState(() {
                      _pickedImageBytes = bytes;
                      _pickedImageBase64 = b64;
                      _photoRemoved = false;
                    });
                  },
                  onImageRemoved: () {
                    setState(() {
                      _pickedImageBytes = null;
                      _pickedImageBase64 = null;
                      _photoRemoved = true;
                    });
                  },
                ),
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
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _firstNameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'First Name *',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'First name is required'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _surnameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Surname'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: const InputDecoration(
                  labelText: 'Mobile Number *',
                  hintText: '10-digit mobile number',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) => AppConstants.validateFixedDigits(
                  v,
                  length: 10,
                  label: 'Mobile number',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isNotEmpty && (!s.contains('@') || !s.contains('.'))) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _dobCtrl,
                      readOnly: true,
                      onTap: _pickDob,
                      decoration: const InputDecoration(
                        labelText: 'Date of Birth',
                        hintText: 'YYYY-MM-DD',
                        prefixIcon: Icon(Icons.calendar_today_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _ageCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      decoration: const InputDecoration(labelText: 'Age'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedGender,
                decoration: const InputDecoration(
                  labelText: 'Gender',
                  prefixIcon: Icon(Icons.wc_rounded),
                ),
                items: const ['Male', 'Female', 'Others']
                    .map(
                      (g) => DropdownMenuItem<String>(value: g, child: Text(g)),
                    )
                    .toList(),
                onChanged: (val) => setState(() => _selectedGender = val),
              ),
              const SizedBox(height: 12),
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
            ),
          ],
        ),
      ),
    );
  }
}
