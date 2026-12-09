import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';

import '../../data/models/hospital_dashboard_response.dart';
import '../widgets/appointment_calendar_card.dart';

class HospitalDashboardController extends GetxController {
  HospitalDashboardController(this.hospitalId);
  final int hospitalId;

  final RxBool _isLoading = false.obs;
  final RxBool _calendarLoading = false.obs;
  final RxString _errorMessage = ''.obs;
  final RxString _selectedMonth = DateFormat('yyyy-MM')
      .format(DateTime.now())
      .obs;
  final Rx<HospitalDashboardData?> _dashboardData = Rx<HospitalDashboardData?>(
    null,
  );
  final RxMap<String, List<Map<String, dynamic>>> _appointmentsByDate =
      <String, List<Map<String, dynamic>>>{}.obs;
  final RxList<dynamic> _upcomingV2 = <dynamic>[].obs;

  bool get isLoading => _isLoading.value;
  bool get calendarLoading => _calendarLoading.value;
  String get errorMessage => _errorMessage.value;
  String get selectedMonth => _selectedMonth.value;
  HospitalDashboardData? get dashboardData => _dashboardData.value;
  Map<String, List<Map<String, dynamic>>> get appointmentsByDate =>
      _appointmentsByDate;
  List<dynamic> get upcomingAppointments => _upcomingV2.isNotEmpty
      ? _upcomingV2
      : (_dashboardData.value?.upcomingAppointments ?? const []);

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadDashboard();
    });
  }

  Future<void> loadDashboard({String? month}) async {
    if (month != null && month.isNotEmpty) {
      _selectedMonth.value = month;
    }
    try {
      _isLoading.value = true;
      _errorMessage.value = '';

      final authController = Get.find<AuthController>();
      final response = await authController.loadHospitalDashboard(
        hospitalId,
        month: _selectedMonth.value,
      );
      _dashboardData.value = response.data;
    } catch (e) {
      _errorMessage.value = 'Failed to load hospital dashboard: $e';
    } finally {
      _isLoading.value = false;
    }

    // Load full appointment list + 7-day upcoming visits for the calendar UI
    await _loadCalendarAndUpcoming();
  }

  Future<dynamic> _safeGetData(String path) async {
    try {
      final res = await Get.find<ApiServices>().get(path);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _safePostData(String path, Map<String, dynamic> body) async {
    try {
      final res = await Get.find<ApiServices>().post(path, data: body);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadCalendarAndUpcoming() async {
    _calendarLoading.value = true;
    try {
      final today = DateTime.now();
      final nextWeek = today.add(const Duration(days: 7));
      final results = await Future.wait<dynamic>([
        _safeGetData(ApiEndpoints.getAppointmentList),
        _safePostData(ApiEndpoints.upcomingAppointmentsV2, {
          'from': DateFormat('yyyy-MM-dd').format(today),
          'to': DateFormat('yyyy-MM-dd').format(nextWeek),
          'hospital_id': hospitalId,
        }),
      ]);

      final listRes = results[0];
      List<dynamic>? rawList;
      if (listRes is Map && listRes['data'] is List) {
        rawList = listRes['data'] as List;
      } else if (listRes is List) {
        rawList = listRes;
      }

      final mapped = buildCalendarAppointmentsMap(
        rawAppointments: rawList,
        calendarDataRaw: _dashboardData.value?.calendarData.appointmentsByDate,
      );
      _appointmentsByDate.assignAll(mapped);

      final upRes = results[1];
      if (upRes is Map && upRes['data'] is List) {
        _upcomingV2.assignAll(upRes['data'] as List);
      }
    } catch (_) {
      // Non-blocking enrichment; fallback to dashboardData.calendarData
    } finally {
      _calendarLoading.value = false;
    }
  }

  void clearError() {
    _errorMessage.value = '';
  }
}
