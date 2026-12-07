import 'package:get/get.dart' hide Response;
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';

class AdminAppointmentRepository {
  AdminAppointmentRepository()
    : _apiService = Get.isRegistered<ApiServices>()
          ? Get.find<ApiServices>()
          : ApiServices();
  final ApiServices _apiService;

  Future<Map<String, dynamic>> addAppointment(
    Map<String, dynamic> appointmentData,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.storeAppointment,
      data: appointmentData,
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to add appointment',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<List<dynamic>> getAppointmentList() async {
    final response = await _apiService.get(ApiEndpoints.getAppointmentList);
    if (response.data is Map && response.data['data'] is List) {
      return response.data['data'] as List<dynamic>;
    }
    if (response.data is Map && response.data['status'] == false) {
      return [];
    }
    throw Exception(
      ApiServices.extractErrorMessage(
        response.data,
        fallback: 'Failed to get appointment list',
      ),
    );
  }

  Future<List<dynamic>> getDoctorAppointments(int doctorId) async {
    final allAppointments = await getAppointmentList();
    final filtered = allAppointments.where((raw) {
      if (raw is! Map) return false;
      return raw['doctor_id']?.toString() == doctorId.toString();
    }).toList();
    if (filtered.isNotEmpty) return filtered;

    final today = DateTime.now().toIso8601String().split('T').first;
    final response = await _apiService.post(
      ApiEndpoints.doctorAppointments,
      data: {'doctor_id': doctorId, 'appointment_date': today},
    );
    if (response.data is Map && response.data['data'] is List) {
      return response.data['data'] as List<dynamic>;
    }
    return [];
  }

  Future<Map<String, dynamic>> updateAppointment(
    Map<String, dynamic> appointmentData,
  ) async {
    final response = await _apiService.put(
      ApiEndpoints.updateAppointments,
      data: appointmentData,
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to update appointment',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> updateStatus({
    required int id,
    required String status,
    String? completeDate,
  }) async {
    final response = await _apiService.put(
      ApiEndpoints.appointmentStatusUpdate,
      data: {
        'id': id,
        'appointment_status': status,
        if (completeDate != null) 'complete_date': completeDate,
      },
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to update status',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> rescheduleAppointment(
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.rescheduleAppointment,
      data: payload,
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to reschedule appointment',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> addSummary(Map<String, dynamic> payload) async {
    final response = await _apiService.post(
      ApiEndpoints.addAppointmentSummary,
      data: payload,
    );
    if (response.data is Map<String, dynamic>) {
      final map = response.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to save appointment summary',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> deleteAppointment(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.deleteAppointment,
      data: {'id': id},
    );
    if (response.data is Map<String, dynamic>) {
      return response.data as Map<String, dynamic>;
    }
    throw Exception('Unexpected response format');
  }
}
