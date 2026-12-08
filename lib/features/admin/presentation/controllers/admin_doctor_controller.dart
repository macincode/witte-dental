import 'package:get/get.dart';
import 'package:witte_dental_pms/features/admin/presentation/repositories/admin_doctor_repo.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';

class AdminDoctorController extends GetxController {
  final AdminDoctorRepository _adminDoctorRepository = AdminDoctorRepository();
  final RxList<dynamic> adminDoctorList = <dynamic>[].obs;
  final RxList<dynamic> departments = <dynamic>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isSubmitting = false.obs;

  Future<void> loadDepartments() async {
    try {
      final list = await _adminDoctorRepository.getDoctorDepartments();
      departments.assignAll(list);
    } catch (e) {
      dPrint('Error loading departments: $e');
    }
  }

  Future<bool> addDoctorData(Map<String, dynamic> doctorData) async {
    if (isSubmitting.value) return false;
    isSubmitting.value = true;
    try {
      final response = await _adminDoctorRepository.addDoctor(doctorData);
      if (response['status'] == true) {
        await getDoctorListData();
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Doctor added successfully').toString(),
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
    } finally {
      isSubmitting.value = false;
    }
    return false;
  }

  Future<List<dynamic>> getDoctorListData() async {
    try {
      isLoading.value = true;
      final response = await _adminDoctorRepository.getDoctorList();
      adminDoctorList.assignAll(response);
      return response;
    } catch (e) {
      dPrint('Error fetching Doctor List: $e');
      return [];
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> updateDoctorData(Map<String, dynamic> doctorData) async {
    try {
      final response = await _adminDoctorRepository.updateDoctor(doctorData);
      if (response['status'] == true) {
        await getDoctorListData();
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Doctor details updated successfully')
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

  Future<bool> deleteDoctorData(int doctorId) async {
    try {
      final response = await _adminDoctorRepository.deleteDoctor(doctorId);
      if (response['status'] == true) {
        adminDoctorList.removeWhere((d) => d['id'] == doctorId);
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Doctor deleted successfully').toString(),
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
}
