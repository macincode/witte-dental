import 'dart:async' show Completer;

import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/features/admin/presentation/repositories/admin_appointment_repo.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';

class AdminAppointmentController extends GetxController {
  final AdminAppointmentRepository _adminAppointmentRepository =
      AdminAppointmentRepository();
  final RxList<dynamic> adminAppointmentList = <dynamic>[].obs;
  final RxBool isLoading = false.obs;

  Future<bool> addAppointmentData(Map<String, dynamic> appointmentData) async {
    try {
      final response = await _adminAppointmentRepository.addAppointment(
        appointmentData,
      );
      if (response['status'] == true) {
        await getAppointmentListData();
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Appointment added successfully').toString(),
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

  Future<List<dynamic>> getAppointmentListData({int? doctorId}) async {
    try {
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        final frameDone = Completer<void>();
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!frameDone.isCompleted) frameDone.complete();
        });
        await frameDone.future;
      }
      isLoading.value = true;
      final response = doctorId != null
          ? await _adminAppointmentRepository.getDoctorAppointments(doctorId)
          : await _adminAppointmentRepository.getAppointmentList();
      adminAppointmentList.assignAll(response);
      return response;
    } catch (e) {
      dPrint('Error fetching Appointment List: $e');
      return [];
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> updateAppointmentData(
    Map<String, dynamic> appointmentData,
  ) async {
    try {
      final response = await _adminAppointmentRepository.updateAppointment(
        appointmentData,
      );
      if (response['status'] == true) {
        await getAppointmentListData();
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Appointment details updated successfully')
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

  Future<bool> updateStatus(int id, String status) async {
    try {
      final today = DateTime.now().toIso8601String().split('T').first;
      final response = await _adminAppointmentRepository.updateStatus(
        id: id,
        status: status,
        completeDate: status.toLowerCase() == 'completed' ? today : null,
      );
      if (response['status'] == true) {
        await getAppointmentListData();
        Get.snackbar(
          'Success',
          'Status updated to $status',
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

  Future<bool> rescheduleAppointmentData(Map<String, dynamic> payload) async {
    try {
      final response = await _adminAppointmentRepository.rescheduleAppointment(
        payload,
      );
      if (response['status'] == true) {
        await getAppointmentListData();
        Get.snackbar(
          'Success',
          (response['message'] ?? 'Appointment rescheduled successfully')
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

  Future<bool> deleteAppointmentData(int appointmentId) async {
    try {
      final response = await _adminAppointmentRepository.deleteAppointment(
        appointmentId,
      );
      if (response['status'] == true) {
        adminAppointmentList.removeWhere((a) => a['id'] == appointmentId);
        Get.snackbar(
          'Success',
          'Appointment deleted successfully',
          snackPosition: SnackPosition.BOTTOM,
        );
        return true;
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to delete appointment',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
    return false;
  }
}
