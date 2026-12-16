import 'package:dio/dio.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/admin_login_response.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/admin_dashboard_response.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/hospital_dashboard_response.dart';

class AuthApiService {
  AuthApiService(this._apiService);
  final ApiServices _apiService;

  // Unified Enhanced Login - /api/enhanced/login
  Future<AdminLoginResponse> enhancedLogin(
    String identifier,
    String password, {
    int? memberId,
  }) async {
    final trimmed = identifier.trim();
    final isEmail = trimmed.contains('@');
    final payload = <String, dynamic>{
      if (isEmail) 'email': trimmed else 'phone': trimmed,
      'password': password,
      if (memberId != null) 'member_id': memberId,
    };

    final response = await _apiService.post(
      ApiEndpoints.enhancedLogin,
      data: payload,
    );

    if (response.data is Map<String, dynamic>) {
      return AdminLoginResponse.fromJson(response.data as Map<String, dynamic>);
    }
    return AdminLoginResponse(
      status: false,
      message: ApiServices.extractErrorMessage(response.data),
    );
  }

  // Patient Mobile Check - /api/check_patient_mobile
  Future<Map<String, dynamic>> checkPatientMobile(String phone) async {
    final response = await _apiService.post(
      ApiEndpoints.checkPatientMobile,
      data: {'phone': phone.trim()},
    );
    if (response.data is Map<String, dynamic>) {
      return response.data as Map<String, dynamic>;
    }
    return {'status': false, 'message': 'Unable to verify mobile number'};
  }

  // Super Admin Login - /api/superadmin/login
  Future<AdminLoginResponse> superAdminLogin(
    String email,
    String password,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.superAdminLogin,
      data: {'email': email, 'password': password},
    );
    return AdminLoginResponse.fromJson(response.data as Map<String, dynamic>);
  }

  // Business Admin Login - /api/admin/login
  Future<AdminLoginResponse> businessAdminLogin(
    String email,
    String password,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.adminLogin,
      data: {'email': email, 'password': password},
    );
    return AdminLoginResponse.fromJson(response.data as Map<String, dynamic>);
  }

  // Unified Staff Login - /api/login (Doctor/Staff/Patient)
  Future<AdminLoginResponse> staffLogin(String email, String password) async {
    final response = await _apiService.post(
      ApiEndpoints.staffLogin,
      data: {'email': email, 'password': password},
    );
    return AdminLoginResponse.fromJson(response.data as Map<String, dynamic>);
  }

  // Admin Dashboard - /api/admin/dashboard
  Future<AdminDashboardResponse> getAdminDashboard(String businessId) async {
    final response = await _apiService.get(
      ApiEndpoints.adminDashboard,
      options: Options(
        headers: {'X-Business-ID': businessId},
        extra: const {
          'suppressErrorPage': true,
          'retryOnConnectionReset': true,
        },
      ),
    );
    return AdminDashboardResponse.fromJson(
      response.data as Map<String, dynamic>,
    );
  }

  // Hospital Dashboard - /api/dashboard/home
  Future<HospitalDashboardResponse> getHospitalDashboard(
    int hospitalId, {
    String? month,
  }) async {
    final query = {
      'hospital_id': hospitalId,
      if (month != null && month.isNotEmpty) 'month': month,
    };
    final opts = Options(
      validateStatus: (s) => s != null && s <= 499,
      extra: const {'suppressErrorPage': true, 'retryOnConnectionReset': true},
    );
    Response response;
    try {
      response = await _apiService.get(
        ApiEndpoints.dashboardHome,
        queryParameters: query,
        options: opts,
      );
      if ((response.statusCode ?? 500) >= 500) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        response = await _apiService.get(
          ApiEndpoints.dashboardHome,
          queryParameters: query,
          options: opts,
        );
      }
    } catch (_) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      response = await _apiService.get(
        ApiEndpoints.dashboardHome,
        queryParameters: query,
        options: opts,
      );
    }
    if (response.data is Map) {
      return HospitalDashboardResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    }
    throw Exception(ApiServices.extractErrorMessage(response.data));
  }

  // Role-based dashboard - /api/dashboard/role-based
  Future<Map<String, dynamic>> getRoleBasedDashboard() async {
    final response = await _apiService.get(
      ApiEndpoints.roleBasedDashboard,
      options: Options(
        validateStatus: (s) => s != null && s <= 499,
        extra: const {
          'suppressErrorPage': true,
          'retryOnConnectionReset': true,
        },
      ),
    );
    if (response.data is Map<String, dynamic>) {
      return response.data as Map<String, dynamic>;
    }
    return {'success': false};
  }

  // Switch active hospital - /api/hospital/switch
  Future<Map<String, dynamic>> switchHospital(int hospitalId) async {
    final response = await _apiService.post(
      ApiEndpoints.switchHospitalContext,
      data: {'hospital_id': hospitalId},
    );
    if (response.data is Map<String, dynamic>) {
      return response.data as Map<String, dynamic>;
    }
    return {'status': false};
  }

  Future<void> logout({
    String? deviceToken,
    Map<String, dynamic>? headers,
  }) async {
    await _apiService.post(
      ApiEndpoints.logout,
      data: {
        if (deviceToken != null && deviceToken.isNotEmpty)
          'device_token': deviceToken,
      },
      options: Options(
        headers: headers,
        validateStatus: (status) => status != null && status <= 499,
        sendTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
        extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
      ),
    );
  }

  Future<Map<String, dynamic>> deleteAccount(
    String password, {
    String? reason,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.deleteAccount,
      data: {
        'password': password,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    if (response.data is Map) {
      return Map<String, dynamic>.from(response.data as Map);
    }
    return {
      'status': false,
      'message': ApiServices.extractErrorMessage(response.data),
    };
  }
}
