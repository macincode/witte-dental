import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/controllers/theme_controller.dart';
import '../../../core/services/dio_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../shared/widgets/app_avatar.dart';

/// Shared bottom-sheet modal allowing Super Admin (1), Admin (2), Doctor (3),
/// and Staff (4) to update their profile photo and personal details.
class ProfileEditSheet {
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
        child: _ProfileEditForm(
          initialProfile: initialProfile,
          onSaved: onSaved,
        ),
      ),
    );
  }
}

class _ProfileEditForm extends StatefulWidget {
  const _ProfileEditForm({required this.initialProfile, this.onSaved});

  final Map<String, dynamic> initialProfile;
  final ValueChanged<Map<String, dynamic>>? onSaved;

  @override
  State<_ProfileEditForm> createState() => _ProfileEditFormState();
}

class _ProfileEditFormState extends State<_ProfileEditForm> {
  final _formKey = GlobalKey<FormState>();
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  late final TextEditingController _firstNameCtrl;
  late final TextEditingController _surnameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _dobCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _qualificationCtrl;
  late final TextEditingController _addressCtrl;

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
      final fullName = _clean(p['name'] ?? user?.name);
      if (fullName.isNotEmpty) {
        final parts = fullName.split(RegExp(r'\s+'));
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
    final initialDob = DateTime.tryParse(_dobCtrl.text.trim());
    final rawAge = _clean(p['age']);
    _ageCtrl = TextEditingController(
      text: rawAge.isNotEmpty
          ? rawAge
          : (initialDob != null
                ? '${AppConstants.calculateAgeFromDob(initialDob)}'
                : ''),
    );
    _qualificationCtrl = TextEditingController(
      text: _clean(p['qualification']),
    );
    _addressCtrl = TextEditingController(text: _clean(p['address']));
    _selectedGender = _normalizeGender(p['gender']);
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _surnameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _dobCtrl.dispose();
    _ageCtrl.dispose();
    _qualificationCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final initial = DateTime.tryParse(_dobCtrl.text.trim()) ?? DateTime(1990);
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

    final user = _auth.currentUser;
    if (user == null) return;

    final roleId = user.roleId;
    final p = widget.initialProfile;
    final firstName = _firstNameCtrl.text.trim();
    final surname = _surnameCtrl.text.trim();
    final fullName = '$firstName $surname'.trim();
    final existingImage = _clean(p['image'] ?? user.image);
    final imageValue = _photoRemoved
        ? ''
        : (_pickedImageBase64 ?? existingImage);

    final aadhar = _clean(p['aadhar_number']);
    final useAdminStaffEndpoint =
        roleId == AppConstants.roleIdStaff &&
        _auth.isAdminStaff &&
        aadhar.length == 12;

    final payload = <String, dynamic>{
      'id': user.id,
      'name': fullName,
      'first_name': firstName,
      'surname': surname,
      'email': _emailCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'dob': _dobCtrl.text.trim(),
      'age': int.tryParse(_ageCtrl.text.trim()) ?? _ageCtrl.text.trim(),
      'gender': _selectedGender ?? 'Male',
      'qualification': _qualificationCtrl.text.trim(),
      'address': _addressCtrl.text.trim(),
      if (useAdminStaffEndpoint) ...{
        if (p['staff_category_id'] != null)
          'staff_category_id': p['staff_category_id'],
        'aadhar_number': aadhar,
        if (_pickedImageBase64 != null) 'image': _pickedImageBase64,
      } else ...{
        if (roleId != AppConstants.roleIdStaff || _pickedImageBase64 != null)
          'image': imageValue,
      },
    };

    setState(() => _saving = true);
    try {
      final res = useAdminStaffEndpoint
          ? await _api.put(
              ApiEndpoints.updateStaff,
              data: payload,
              options: Options(validateStatus: (s) => s != null && s <= 500),
            )
          : await _api.post(
              switch (roleId) {
                AppConstants.roleIdDoctor => ApiEndpoints.doctorProfile,
                AppConstants.roleIdStaff => ApiEndpoints.staffProfile,
                _ => ApiEndpoints.adminProfile,
              },
              data: payload,
              options: Options(validateStatus: (s) => s != null && s <= 500),
            );

      final body = res.data;
      final ok =
          res.statusCode != null &&
          res.statusCode! < 300 &&
          !(body is Map && body['status'] == false);

      if (!ok) {
        final msg =
            (roleId == AppConstants.roleIdStaff &&
                !useAdminStaffEndpoint &&
                _pickedImageBase64 != null &&
                (res.statusCode ?? 200) >= 500)
            ? 'Staff profile photo upload is currently unavailable for this role. Try saving without changing the photo, or ask a Clinic Admin to update your photo.'
            : ApiServices.extractErrorMessage(
                body,
                fallback: 'Failed to update profile.',
              );
        Get.snackbar('Update Failed', msg, snackPosition: SnackPosition.BOTTOM);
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
        ...p,
        'id': user.id,
        'name': fullName,
        'first_name': firstName,
        'surname': surname,
        'email': payload['email'],
        'phone': payload['phone'],
        'dob': payload['dob'],
        'age': payload['age'],
        'gender': payload['gender'],
        'qualification': payload['qualification'],
        'address': payload['address'],
        if (_photoRemoved) 'image': '',
        ...serverRecord,
      };

      await _auth.updateCurrentUserProfile(merged);
      widget.onSaved?.call(_auth.userProfile);

      if (mounted) {
        Navigator.of(context).pop();
        Get.snackbar(
          'Profile Updated',
          'Your profile details have been saved.',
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
    final p = widget.initialProfile;
    final user = _auth.currentUser;
    final existingImage = _clean(p['image'] ?? user?.image);
    final previewName =
        '${_firstNameCtrl.text.trim()} ${_surnameCtrl.text.trim()}'.trim();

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
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.manage_accounts_rounded,
                      size: 20,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Edit Profile',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'Update your photo and personal details',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.65),
            ),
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
                  displayName: previewName.isNotEmpty
                      ? previewName
                      : (user?.name ?? 'User'),
                  existingImageUrl: existingImage,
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
                  labelText: 'Phone Number *',
                  hintText: '10-digit mobile number',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) => AppConstants.validateFixedDigits(
                  v,
                  length: 10,
                  label: 'Phone number',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email Address *',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.isEmpty) return 'Email is required';
                  if (!text.contains('@') || !text.contains('.')) {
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
                        labelText: 'Date of Birth *',
                        hintText: 'YYYY-MM-DD',
                        prefixIcon: Icon(Icons.calendar_today_outlined),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Date of birth is required'
                          : null,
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
                      decoration: const InputDecoration(labelText: 'Age *'),
                      validator: (v) {
                        final n = int.tryParse((v ?? '').trim());
                        if (n == null || n < 0 || n > 150) {
                          return 'Valid age';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedGender,
                decoration: const InputDecoration(
                  labelText: 'Gender *',
                  prefixIcon: Icon(Icons.wc_rounded),
                ),
                items: const ['Male', 'Female', 'Others']
                    .map(
                      (g) => DropdownMenuItem<String>(value: g, child: Text(g)),
                    )
                    .toList(),
                onChanged: (val) => setState(() => _selectedGender = val),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Gender is required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _qualificationCtrl,
                decoration: InputDecoration(
                  labelText: user?.roleId == AppConstants.roleIdStaff
                      ? 'Qualification'
                      : 'Qualification *',
                  hintText: user?.roleId == AppConstants.roleIdDoctor
                      ? 'e.g. BDS, MDS'
                      : 'e.g. MBA, B.Sc, BDS',
                  prefixIcon: const Icon(Icons.school_outlined),
                ),
                validator: (v) {
                  if (user?.roleId != AppConstants.roleIdStaff &&
                      (v == null || v.trim().isEmpty)) {
                    return 'Qualification is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Address *',
                  hintText: 'Enter clinic or residential address',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Address is required'
                    : null,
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
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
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
                    : const Icon(Icons.check_rounded, size: 19),
                label: Text(
                  _saving ? 'Saving...' : 'Save Changes',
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
