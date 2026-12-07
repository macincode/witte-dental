import 'package:get/get.dart' hide Response;
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';

class AdminDoctorRepository {
  AdminDoctorRepository()
    : _apiService = Get.isRegistered<ApiServices>()
          ? Get.find<ApiServices>()
          : ApiServices();
  final ApiServices _apiService;

  Future<Map<String, dynamic>> addDoctor(
    Map<String, dynamic> doctorData,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.storeDoctor,
      data: doctorData,
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(map, fallback: 'Failed to add doctor'),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<List<dynamic>> getDoctorList() async {
    final response = await _apiService.get(ApiEndpoints.getDoctorList);
    if (response.data is Map && response.data['data'] is List) {
      return response.data['data'] as List<dynamic>;
    }
    if (response.data is Map && response.data['status'] == false) {
      return [];
    }
    throw Exception(
      ApiServices.extractErrorMessage(
        response.data,
        fallback: 'Failed to get doctor list',
      ),
    );
  }

  Future<List<dynamic>> getDoctorDepartments() async {
    final response = await _apiService.get(ApiEndpoints.getDoctorDepartments);
    if (response.data is Map && response.data['data'] is List) {
      return response.data['data'] as List<dynamic>;
    }
    return [];
  }

  Future<Map<String, dynamic>> updateDoctor(
    Map<String, dynamic> doctorData,
  ) async {
    final response = await _apiService.put(
      ApiEndpoints.updateDoctor,
      data: doctorData,
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to update doctor',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> deleteDoctor(
    int id, {
    bool isChecked = true,
  }) async {
    final response = await _apiService.delete(
      ApiEndpoints.deleteDoctor,
      data: {'id': id, 'isChecked': isChecked},
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to delete doctor',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }
}
