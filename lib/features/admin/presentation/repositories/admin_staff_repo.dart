import 'package:get/get.dart' hide Response;
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';

class AdminStaffRepository {
  AdminStaffRepository()
    : _apiService = Get.isRegistered<ApiServices>()
          ? Get.find<ApiServices>()
          : ApiServices();
  final ApiServices _apiService;

  Future<Map<String, dynamic>> addStaff(Map<String, dynamic> staffData) async {
    final response = await _apiService.post(
      ApiEndpoints.storeStaff,
      data: staffData,
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(map, fallback: 'Failed to add staff'),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<List<dynamic>> getStaffList() async {
    final response = await _apiService.get(ApiEndpoints.getStaffList);
    if (response.data is Map && response.data['data'] is List) {
      return response.data['data'] as List<dynamic>;
    }
    if (response.data is Map && response.data['status'] == false) {
      return [];
    }
    throw Exception(
      ApiServices.extractErrorMessage(
        response.data,
        fallback: 'Failed to get staff list',
      ),
    );
  }

  Future<List<dynamic>> getStaffCategories() async {
    final response = await _apiService.get(ApiEndpoints.getStaffCategories);
    if (response.data is Map && response.data['data'] is List) {
      return response.data['data'] as List<dynamic>;
    }
    return [];
  }

  Future<Map<String, dynamic>> updateStaff(
    Map<String, dynamic> staffData,
  ) async {
    final response = await _apiService.put(
      ApiEndpoints.updateStaff,
      data: staffData,
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to update staff',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> deleteStaff(
    int staffId, {
    bool isChecked = true,
  }) async {
    final response = await _apiService.delete(
      ApiEndpoints.deleteStaff,
      data: {'id': staffId, 'isChecked': isChecked},
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to delete staff',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }
}
