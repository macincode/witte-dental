import 'package:get/get.dart';
import 'package:witte_dental_pms/features/admin/presentation/repositories/admin_patient_repo.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';

class AdminPatientController extends GetxController {
  final AdminPatientRepository _adminPatientRepository =
      AdminPatientRepository();
  final RxList<dynamic> adminPatientList = <dynamic>[].obs;
  final RxBool isLoading = false.obs;

  Future<bool> addPatientData(Map<String, dynamic> patientData) async {
    try {
      final response = await _adminPatientRepository.addPatient(patientData);
      if (response['status'] == true) {
        await getPatientListData();
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Patient added successfully').toString(),
          snackPosition: SnackPosition.BOTTOM,
        );
        return true;
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        e.toString().replaceFirst('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
    return false;
  }

  Future<List<dynamic>> getPatientListData({bool? includeShared}) async {
    try {
      isLoading.value = true;
      var shared = includeShared ?? false;
      if (includeShared == null && Get.isRegistered<AuthController>()) {
        final biz = Get.find<AuthController>().currentBusiness;
        final rawShare =
            biz?['share_patients_across_branches'] ??
            (biz?['settings'] is Map
                ? (biz!['settings'] as Map)['share_patients_across_branches']
                : null);
        shared = rawShare == true || rawShare == 1 || '$rawShare' == '1';
      }
      final response = await _adminPatientRepository.getPatientList(
        includeShared: shared,
      );
      adminPatientList.assignAll(response);
      return response;
    } catch (e) {
      dPrint('Error fetching Patient List: $e');
      return [];
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> updatePatientData(Map<String, dynamic> patientData) async {
    try {
      final response = await _adminPatientRepository.updatePatient(patientData);
      if (response['status'] == true) {
        await getPatientListData();
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Patient details updated successfully')
              .toString(),
          snackPosition: SnackPosition.BOTTOM,
        );
        return true;
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        e.toString().replaceFirst('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
    return false;
  }

  Future<void> deletePatientData(String patientId) async {
    try {
      final response = await _adminPatientRepository.deletePatient(
        patientId: patientId,
      );
      if (response['status'] == true) {
        adminPatientList.removeWhere(
          (patient) => patient['id'].toString() == patientId,
        );
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Patient deleted successfully').toString(),
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        e.toString().replaceFirst('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<List<dynamic>> searchGlobalPatients(String query) {
    return _adminPatientRepository.searchGlobalPatients(query);
  }

  Future<String> generateAiSummary(String patientId) async {
    final res = await _adminPatientRepository.generateAiSummary(patientId);
    return (res['summary'] ?? res['data'] ?? '').toString();
  }
}
