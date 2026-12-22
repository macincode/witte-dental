import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/admin_login_response.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/admin_dashboard_response.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/hospital_dashboard_response.dart';

class AuthRepository {
  AuthRepository(this._apiService, this._hiveService);
  final AuthApiService _apiService;
  final HiveService _hiveService;

  Future<AdminLoginResponse> enhancedLogin(
    String identifier,
    String password, {
    int? memberId,
    bool persist = true,
  }) async {
    final response = await _apiService.enhancedLogin(
      identifier,
      password,
      memberId: memberId,
    );
    if (persist && response.isSuccess && response.token != null) {
      await _hiveService.saveAuthResponse(response);
    }
    return response;
  }

  Future<Map<String, dynamic>> checkPatientMobile(String phone) {
    return _apiService.checkPatientMobile(phone);
  }

  Future<void> saveAuthResponse(AdminLoginResponse response) {
    return _hiveService.saveAuthResponse(response);
  }

  // Super Admin Login
  Future<AdminLoginResponse> superAdminLogin(
    String email,
    String password,
  ) async {
    final response = await _apiService.superAdminLogin(email, password);
    await _hiveService.saveAuthResponse(response);
    return response;
  }

  // Business Admin Login
  Future<AdminLoginResponse> businessAdminLogin(
    String email,
    String password,
  ) async {
    final response = await _apiService.businessAdminLogin(email, password);
    await _hiveService.saveAuthResponse(response);
    return response;
  }

  // Unified Staff Login (Doctor/Staff/Patient)
  Future<AdminLoginResponse> staffLogin(String email, String password) async {
    final response = await _apiService.staffLogin(email, password);
    await _hiveService.saveAuthResponse(response);
    return response;
  }

  // Admin Dashboard
  Future<AdminDashboardResponse> getAdminDashboard(String businessId) async {
    return _apiService.getAdminDashboard(businessId);
  }

  // Hospital Dashboard
  Future<HospitalDashboardResponse> getHospitalDashboard(
    int hospitalId, {
    String? month,
  }) async {
    return _apiService.getHospitalDashboard(hospitalId, month: month);
  }

  Future<Map<String, dynamic>> getRoleBasedDashboard() {
    return _apiService.getRoleBasedDashboard();
  }

  Future<Map<String, dynamic>> switchHospital(int hospitalId) {
    return _apiService.switchHospital(hospitalId);
  }

  Future<void> saveTenantContext({
    List<dynamic>? businesses,
    dynamic currentBusiness,
    dynamic currentHospital,
    List<dynamic>? membersList,
    Map<String, dynamic>? selectedMember,
  }) {
    return _hiveService.saveTenantContext(
      businesses: businesses,
      currentBusiness: currentBusiness,
      currentHospital: currentHospital,
      membersList: membersList,
      selectedMember: selectedMember,
    );
  }

  Map<String, dynamic>? getSavedBusiness() => _hiveService.getCurrentBusiness();
  Map<String, dynamic>? getSavedHospital() => _hiveService.getCurrentHospital();
  List<dynamic>? getSavedBusinesses() => _hiveService.getBusinesses();
  List<dynamic>? getSavedMembers() => _hiveService.getMembersList();
  Map<String, dynamic>? getSavedSelectedMember() =>
      _hiveService.getSelectedMember();
  Map<String, dynamic>? getSavedUserProfile() => _hiveService.getUserProfile();
  Future<void> saveUserProfile(Map<String, dynamic> profile) =>
      _hiveService.saveUserProfile(profile);

  Future<void> revokeRemoteSession({
    String? deviceToken,
    Map<String, dynamic>? headers,
  }) async {
    try {
      await _apiService.logout(deviceToken: deviceToken, headers: headers);
    } catch (_) {
      // Local session has already been cleared
    }
  }

  Future<void> logout({String? deviceToken}) async {
    await revokeRemoteSession(deviceToken: deviceToken);
    await _hiveService.clearAuthBox();
  }

  Future<Map<String, dynamic>> deleteAccount(
    String password, {
    String? reason,
  }) {
    return _apiService.deleteAccount(password, reason: reason);
  }

  bool isLoggedIn() {
    final authResponse = _hiveService.getAuthResponse();
    return authResponse != null && authResponse.token != null;
  }

  AdminLoginResponse? getAuthResponse() {
    return _hiveService.getAuthResponse();
  }
}
