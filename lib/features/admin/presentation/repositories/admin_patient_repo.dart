import 'package:get/get.dart' hide Response;
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';

class AdminPatientRepository {
  AdminPatientRepository()
    : _apiService = Get.isRegistered<ApiServices>()
          ? Get.find<ApiServices>()
          : ApiServices();
  final ApiServices _apiService;

  Future<Map<String, dynamic>> addPatient(
    Map<String, dynamic> patientData,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.storePatient,
      data: patientData,
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(map, fallback: 'Failed to add patient'),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<List<dynamic>> getPatientList({bool includeShared = false}) async {
    final response = await _apiService.get(
      ApiEndpoints.getPatientList,
      queryParameters: includeShared ? const {'include_shared': 1} : null,
    );
    if (response.data is Map && response.data['data'] is List) {
      return response.data['data'] as List<dynamic>;
    }
    if (response.data is Map && response.data['status'] == false) {
      return [];
    }
    throw Exception(
      ApiServices.extractErrorMessage(
        response.data,
        fallback: 'Failed to get patient list',
      ),
    );
  }

  Future<Map<String, dynamic>> updatePatient(
    Map<String, dynamic> patientData,
  ) async {
    final response = await _apiService.put(
      ApiEndpoints.updatePatient,
      data: patientData,
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to update patient',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> deletePatient({
    required String patientId,
  }) async {
    final response = await _apiService.delete(
      ApiEndpoints.deletePatient,
      data: {'id': patientId},
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to delete patient',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<List<dynamic>> searchGlobalPatients(String search) async {
    final response = await _apiService.get(
      ApiEndpoints.globalPatientSearch,
      queryParameters: {'search': search},
    );
    if (response.data is Map && response.data['data'] is List) {
      return response.data['data'] as List<dynamic>;
    }
    return [];
  }

  Future<Map<String, dynamic>> generateAiSummary(String patientId) async {
    final response = await _apiService.post(
      ApiEndpoints.generateAiSummary,
      data: {'patient_id': patientId},
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Unable to generate AI summary',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }
}
