import 'package:get/get.dart';
import 'package:witte_dental_pms/features/admin/presentation/repositories/admin_staff_repo.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';

class AdminStaffController extends GetxController {
  final AdminStaffRepository _adminStaffRepository = AdminStaffRepository();
  final RxList<dynamic> adminStaffList = <dynamic>[].obs;
  final RxList<dynamic> staffCategories = <dynamic>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isSubmitting = false.obs;

  Future<void> loadStaffCategories() async {
    try {
      final categories = await _adminStaffRepository.getStaffCategories();
      staffCategories.assignAll(categories);
    } catch (e) {
      dPrint('Error loading staff categories: $e');
    }
  }

  Future<bool> addStaffData(Map<String, dynamic> staffData) async {
    if (isSubmitting.value) return false;
    isSubmitting.value = true;
    try {
      final response = await _adminStaffRepository.addStaff(staffData);
      if (response['status'] == true) {
        await getStaffListData();
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Staff added successfully').toString(),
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

  Future<List<dynamic>> getStaffListData() async {
    try {
      isLoading.value = true;
      final response = await _adminStaffRepository.getStaffList();
      adminStaffList.assignAll(response);
      return response;
    } catch (e) {
      dPrint('Error fetching Staff List: $e');
      return [];
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> updateStaffData(Map<String, dynamic> staffData) async {
    try {
      final response = await _adminStaffRepository.updateStaff(staffData);
      if (response['status'] == true) {
        await getStaffListData();
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Staff details updated successfully')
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

  Future<bool> deleteStaffData(int staffId) async {
    try {
      final response = await _adminStaffRepository.deleteStaff(staffId);
      if (response['status'] == true) {
        adminStaffList.removeWhere((staff) => staff['id'] == staffId);
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Staff deleted successfully').toString(),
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
