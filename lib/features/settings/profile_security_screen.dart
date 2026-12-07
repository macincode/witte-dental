import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';

class ProfileSecurityScreen extends StatefulWidget {
  const ProfileSecurityScreen({super.key});

  @override
  State<ProfileSecurityScreen> createState() => _ProfileSecurityScreenState();
}

class _ProfileSecurityScreenState extends State<ProfileSecurityScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final _formKey = GlobalKey<FormState>();

  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  String? _changePasswordEndpoint(int roleId) {
    switch (roleId) {
      case AppConstants.roleIdDoctor:
        return ApiEndpoints.doctorChangePassword;
      case AppConstants.roleIdStaff:
        return ApiEndpoints.staffChangePassword;
      case AppConstants.roleIdPatient:
        return ApiEndpoints.patientChangePassword;
      default:
        return null;
    }
  }

  Future<void> _changePassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final user = _auth.currentUser;
    if (user == null) return;

    final endpoint = _changePasswordEndpoint(user.roleId);
    if (endpoint == null) return;

    setState(() => _submitting = true);
    try {
      final isPatientMember =
          user.roleId == AppConstants.roleIdPatient &&
          _auth.selectedMember != null;
      final targetId = isPatientMember ? _auth.selectedMember!['id'] : user.id;

      final payload = <String, dynamic>{
        'id': targetId,
        'password': _passwordCtrl.text,
        'confirm_password': _confirmCtrl.text,
        if (isPatientMember) 'is_member': true,
      };

      final response = await _api.post(endpoint, data: payload);
      final body = response.data;
      final ok =
          response.statusCode != null &&
          response.statusCode! < 300 &&
          !(body is Map && body['status'] == false);

      Get.snackbar(
        ok ? 'Success' : 'Error',
        ok
            ? 'Password updated successfully.'
            : ApiServices.extractErrorMessage(body),
        snackPosition: SnackPosition.BOTTOM,
      );
      if (ok) {
        _passwordCtrl.clear();
        _confirmCtrl.clear();
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Password update failed: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final roleId = user?.roleId ?? 0;
    final endpoint = _changePasswordEndpoint(roleId);

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        title: const Text('Profile & Security'),
        actions: const [HospitalThemeAction()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(
                user?.name ?? 'User',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${user?.email ?? ''}\nPhone: ${user?.phone ?? '-'}'
                '${_auth.staffCategoryName.isNotEmpty ? '\nCategory: ${_auth.staffCategoryName}' : ''}',
              ),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 16),
          if (endpoint == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Self-service password updates for Super Admin and Clinic Admin accounts are managed through the SaaS owner portal.',
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Change Password',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Password must be 6–16 characters and include 1 uppercase letter, 1 number, and 1 special character.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: 'New Password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: AppConstants.validateStrongPassword,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _confirmCtrl,
                        obscureText: _obscure,
                        decoration: const InputDecoration(
                          labelText: 'Confirm Password',
                          border: OutlineInputBorder(),
                        ),
                        validator: (val) {
                          if (val == null || val.isEmpty) {
                            return 'Please confirm your password.';
                          }
                          if (val != _passwordCtrl.text) {
                            return 'Passwords do not match.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _submitting ? null : _changePassword,
                        child: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Update Password'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
