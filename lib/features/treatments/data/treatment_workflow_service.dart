import 'dart:convert';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/dio_service.dart';
import '../../../core/utils/treatment_formatter.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

/// Role & Staff-category policy aligned strictly with web `patientdetail.jsx`,
/// `DiagnosisSummary.jsx`, and `payment.jsx`.
class ClinicalAccessPolicy {
  const ClinicalAccessPolicy._();

  /// Super Admin (1), Admin (2), Doctor (3), and Admin Staff (role 4, category 1)
  /// can diagnose, map treatment plans, edit/book/delete planned treatments,
  /// and record/update clinic payments.
  static bool canManageClinicalTreatment(AuthController auth) {
    final isAdminStaff =
        auth.isAdminStaff ||
        (auth.isStaff &&
            auth.staffCategoryName.trim().toLowerCase() == 'admin');
    return auth.isSuperAdmin ||
        auth.isAdmin ||
        ((auth.isDoctor || isAdminStaff) && auth.hasModuleAccess('treatments'));
  }

  static bool canManageClinicPayments(AuthController auth) {
    if (auth.isSuperAdmin || auth.isAdmin) return true;
    final canActAsClinicUser = auth.isDoctor || auth.isStaff;
    return canActAsClinicUser && auth.hasModuleAccess('accounts');
  }

  /// Patients (5) and non-admin clinical staff (2..5) have read-only access
  /// to patient treatment records; patients can also book appointments and pay
  /// dues online via Razorpay.
  static bool canViewPatientClinicalTabs(AuthController auth) {
    if (canManageClinicalTreatment(auth) || auth.isPatient) return true;
    if (auth.isStaff) {
      final cat = auth.effectiveStaffCategoryId;
      return cat == AppConstants.staffCategoryClinicalAssistant ||
          cat == AppConstants.staffCategoryLaboratory ||
          cat == AppConstants.staffCategoryRadiology ||
          cat == AppConstants.staffCategoryPharmacist;
    }
    return false;
  }
}

class DiagnosisOption {
  const DiagnosisOption({
    required this.id,
    required this.name,
    required this.dname,
    required this.diagnosisType,
    required this.raw,
  });

  factory DiagnosisOption.fromJson(Map<String, dynamic> json) {
    final dname = (json['dname'] ?? json['diagnosis_type_name'] ?? '')
        .toString()
        .trim();
    return DiagnosisOption(
      id: _toInt(json['id']) ?? 0,
      name: (json['name'] ?? '').toString().trim(),
      dname: dname,
      diagnosisType: '${json['diagnosis_type'] ?? ''}',
      raw: Map<String, dynamic>.from(json),
    );
  }

  final int id;
  final String name;
  final String dname;
  final String diagnosisType;
  final Map<String, dynamic> raw;

  bool get isGeneral => dname.toLowerCase().contains('general');
}

class TreatmentPlanOption {
  const TreatmentPlanOption({
    required this.id,
    required this.name,
    required this.diagnosisId,
    required this.diagnosisTypeId,
  });

  factory TreatmentPlanOption.fromJson(Map<String, dynamic> json) {
    return TreatmentPlanOption(
      id: _toInt(json['id']) ?? 0,
      name: (json['treatment_plan'] ?? json['name'] ?? '').toString().trim(),
      diagnosisId: _toInt(json['diagnosis_id']) ?? 0,
      diagnosisTypeId: _toInt(json['diagnosis_type_id']),
    );
  }

  final int id;
  final String name;
  final int diagnosisId;
  final int? diagnosisTypeId;

  Map<String, dynamic> toMappedJson(int index) => {
    'name': name,
    'index': index,
    'id': id,
  };
}

class TreatmentProcedureOption {
  const TreatmentProcedureOption({
    required this.id,
    required this.name,
    required this.treatmentPlanId,
  });

  factory TreatmentProcedureOption.fromJson(Map<String, dynamic> json) {
    return TreatmentProcedureOption(
      id: _toInt(json['id']) ?? 0,
      name: (json['treatment_procedure'] ?? json['sname'] ?? json['name'] ?? '')
          .toString()
          .trim(),
      treatmentPlanId: _toInt(json['treatment_plan_id']) ?? 0,
    );
  }

  final int id;
  final String name;
  final int treatmentPlanId;

  Map<String, dynamic> toMappedJson(int index) => {
    'sname': name,
    'index': index,
    'id': id,
  };
}

class TreatmentMethodOption {
  const TreatmentMethodOption({
    required this.id,
    required this.name,
    required this.treatmentProcedureId,
    required this.price,
  });

  factory TreatmentMethodOption.fromJson(Map<String, dynamic> json) {
    return TreatmentMethodOption(
      id: _toInt(json['id']) ?? 0,
      name: (json['treatment_method'] ?? json['mname'] ?? json['name'] ?? '')
          .toString()
          .trim(),
      treatmentProcedureId: _toInt(json['treatment_procedure_id']) ?? 0,
      price: _toDouble(json['method_price'] ?? json['price']) ?? 0.0,
    );
  }

  final int id;
  final String name;
  final int treatmentProcedureId;
  final double price;

  Map<String, dynamic> toMappedJson(int index) => {
    'mname': name,
    'index': index,
    'id': id,
    'price': price == price.roundToDouble() ? price.toInt() : price,
  };
}

/// 32-tooth clinical state matching `ClinicalAnatomicalOdontogram.jsx`.
class ToothClinicalRecord {
  const ToothClinicalRecord({
    this.depths = const [2, 2, 2],
    this.surfaces = const [],
    this.findings = const [],
  });

  factory ToothClinicalRecord.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ToothClinicalRecord();
    final rawDepths = json['depths'];
    final depths = <int>[2, 2, 2];
    if (rawDepths is List) {
      for (var i = 0; i < 3 && i < rawDepths.length; i++) {
        depths[i] = _toInt(rawDepths[i]) ?? 2;
      }
    }
    return ToothClinicalRecord(
      depths: depths,
      surfaces: (json['surfaces'] is List)
          ? (json['surfaces'] as List).map((e) => '$e').toList()
          : const [],
      findings: (json['findings'] is List)
          ? (json['findings'] as List).map((e) => '$e').toList()
          : const [],
    );
  }

  /// Mesio-Buccal, Buccal, Disto-Buccal probing depths in mm.
  final List<int> depths;

  /// Surfaces: ['O' or 'I', 'M', 'D', 'B', 'L'].
  final List<String> surfaces;

  /// Finding IDs from ClinicalOdontogramCatalog categories.
  final List<String> findings;

  bool get hasAnyAnnotation =>
      findings.isNotEmpty || surfaces.isNotEmpty || depths.any((d) => d >= 4);

  ToothClinicalRecord copyWith({
    List<int>? depths,
    List<String>? surfaces,
    List<String>? findings,
  }) {
    return ToothClinicalRecord(
      depths: depths ?? this.depths,
      surfaces: surfaces ?? this.surfaces,
      findings: findings ?? this.findings,
    );
  }

  Map<String, dynamic> toJson() => {
    'depths': depths,
    'surfaces': surfaces,
    'findings': findings,
  };
}

/// A draft diagnosis item ready for Treatment Plan Mapping.
class DraftDiagnosisItem {
  const DraftDiagnosisItem({
    required this.type,
    required this.problem,
    this.tooth = '',
    this.clinicalChart,
    this.plans = const [],
    this.procedures = const [],
    this.methods = const [],
  });

  final String type; // 'general' or 'tooth'
  final DiagnosisOption problem;
  final String tooth;
  final ToothClinicalRecord? clinicalChart;
  final List<TreatmentPlanOption> plans;
  final List<TreatmentProcedureOption> procedures;
  final List<TreatmentMethodOption> methods;

  bool get isMapped => methods.isNotEmpty || plans.isNotEmpty;

  double get totalPrice => methods.fold<double>(0, (s, m) => s + m.price);

  String get uniqueKey => '${type}_${tooth}_${problem.id}_${problem.name}';

  DraftDiagnosisItem copyWith({
    ToothClinicalRecord? clinicalChart,
    List<TreatmentPlanOption>? plans,
    List<TreatmentProcedureOption>? procedures,
    List<TreatmentMethodOption>? methods,
  }) {
    return DraftDiagnosisItem(
      type: type,
      problem: problem,
      tooth: tooth,
      clinicalChart: clinicalChart ?? this.clinicalChart,
      plans: plans ?? this.plans,
      procedures: procedures ?? this.procedures,
      methods: methods ?? this.methods,
    );
  }

  Map<String, dynamic> toPatientTreatmentJson() {
    return {
      'type': type,
      'problem': problem.raw.isNotEmpty
          ? problem.raw
          : {
              'id': problem.id,
              'diagnosis_type': problem.diagnosisType,
              'name': problem.name,
              'dname': problem.dname,
            },
      'tooth': tooth,
      if (clinicalChart != null) 'clinical_chart': clinicalChart!.toJson(),
      'items': [
        for (var i = 0; i < plans.length; i++) plans[i].toMappedJson(i),
      ],
      'itemsP': [
        for (var i = 0; i < procedures.length; i++)
          procedures[i].toMappedJson(i),
      ],
      'itemsPr': [
        for (var i = 0; i < methods.length; i++) methods[i].toMappedJson(i),
      ],
      'discountPrice': totalPrice == totalPrice.roundToDouble()
          ? totalPrice.toInt()
          : totalPrice,
      'is_booked': false,
    };
  }
}

/// Persisted mapping entry returned from `/treatment_plan_mapping_list`.
class TreatmentMappingEntry {
  const TreatmentMappingEntry({
    required this.id,
    required this.treatmentId,
    required this.patientId,
    required this.doctorId,
    required this.status,
    required this.createdAt,
    required this.type,
    required this.tooth,
    required this.problemName,
    required this.problemId,
    required this.planNames,
    required this.procedureNames,
    required this.methods,
    required this.totalPrice,
    required this.clinicalChart,
    required this.rawPatientTreatment,
  });

  final int id;
  final String treatmentId; // e.g. '#TRE - 123456'
  final int patientId;
  final int? doctorId;
  final String status; // 'waiting' | 'booked' | 'completed'
  final String createdAt;
  final String type; // 'general' | 'tooth'
  final String tooth;
  final String problemName;
  final int? problemId;
  final List<String> planNames;
  final List<String> procedureNames;
  final List<TreatmentMethodOption> methods;
  final double totalPrice;
  final ToothClinicalRecord? clinicalChart;
  final Map<String, dynamic> rawPatientTreatment;

  bool get isBooked {
    final s = status.toLowerCase();
    return s == 'booked' ||
        s == 'completed' ||
        s == 'inprogress' ||
        rawPatientTreatment['is_booked'] == true;
  }

  String get methodSummary => methods.map((m) => m.name).join(', ');
}

class TreatmentCatalog {
  const TreatmentCatalog({
    required this.diagnoses,
    required this.plans,
    required this.procedures,
    required this.methods,
  });

  final List<DiagnosisOption> diagnoses;
  final List<TreatmentPlanOption> plans;
  final List<TreatmentProcedureOption> procedures;
  final List<TreatmentMethodOption> methods;

  List<DiagnosisOption> get generalDiagnoses =>
      diagnoses.where((d) => d.isGeneral).toList();

  List<DiagnosisOption> get toothSpecificDiagnoses =>
      diagnoses.where((d) => !d.isGeneral).toList();

  List<TreatmentPlanOption> plansForDiagnosis(int diagnosisId) {
    final matching = plans.where((p) => p.diagnosisId == diagnosisId).toList();
    return matching.isNotEmpty ? matching : plans;
  }

  List<TreatmentProcedureOption> proceduresForPlans(List<int> planIds) {
    if (planIds.isEmpty) return const [];
    final idSet = planIds.toSet();
    return procedures.where((p) => idSet.contains(p.treatmentPlanId)).toList();
  }

  List<TreatmentMethodOption> methodsForProcedures(List<int> procedureIds) {
    if (procedureIds.isEmpty) return const [];
    final idSet = procedureIds.toSet();
    return methods
        .where((m) => idSet.contains(m.treatmentProcedureId))
        .toList();
  }
}

class PatientMappingFetchResult {
  const PatientMappingFetchResult({
    required this.entries,
    required this.isSameBranch,
  });

  final List<TreatmentMappingEntry> entries;
  final bool isSameBranch;
}

class TreatmentWorkflowService {
  TreatmentWorkflowService([ApiServices? api])
    : _api = api ?? Get.find<ApiServices>();

  final ApiServices _api;

  Future<TreatmentCatalog> fetchCatalog() async {
    final responses = await Future.wait([
      _api.get(ApiEndpoints.diagnosisList),
      _api.get(ApiEndpoints.treatmentPlanList),
      _api.get(ApiEndpoints.treatmentProcedureList),
      _api.get(ApiEndpoints.getTreatmentMethods),
    ]);

    return TreatmentCatalog(
      diagnoses: _extractList(responses[0].data)
          .map(DiagnosisOption.fromJson)
          .where((d) => d.name.isNotEmpty)
          .toList(),
      plans: _extractList(responses[1].data)
          .map(TreatmentPlanOption.fromJson)
          .where((p) => p.name.isNotEmpty)
          .toList(),
      procedures: _extractList(responses[2].data)
          .map(TreatmentProcedureOption.fromJson)
          .where((p) => p.name.isNotEmpty)
          .toList(),
      methods: _extractList(responses[3].data)
          .map(TreatmentMethodOption.fromJson)
          .where((m) => m.name.isNotEmpty)
          .toList(),
    );
  }

  Future<PatientMappingFetchResult> fetchPatientMappings({
    required int patientId,
    String? globalPatientId,
  }) async {
    var isSameBranch = true;
    try {
      final branchRes = await _api.post(
        ApiEndpoints.checkPatientBranchAccess,
        data: {
          'patient_id': patientId,
          if (globalPatientId != null && globalPatientId.isNotEmpty)
            'global_patient_id': globalPatientId,
        },
      );
      final body = branchRes.data;
      if (body is Map && body['is_same_branch'] != null) {
        isSameBranch =
            body['is_same_branch'] == true || body['is_same_branch'] == 1;
      }
    } catch (_) {
      isSameBranch = true;
    }

    if (isSameBranch) {
      final res = await _api.get(ApiEndpoints.treatmentPlanMappingList);
      final raw = _extractList(res.data);
      final entries = <TreatmentMappingEntry>[];
      for (final row in raw) {
        final rowPid = _toInt(row['patient_id']);
        if (rowPid != patientId) continue;
        entries.addAll(_parseMappingRow(row));
      }
      return PatientMappingFetchResult(
        entries: entries.reversed.toList(),
        isSameBranch: true,
      );
    }

    // Cross-branch read-only fallback
    final targetId = (globalPatientId != null && globalPatientId.isNotEmpty)
        ? globalPatientId
        : '$patientId';
    final crossRes = await _api.post(
      ApiEndpoints.crossBranchPatientData,
      data: {'patient_id': targetId, 'type': 'diagnosis'},
    );
    final crossBody = crossRes.data;
    final rawDiag =
        (crossBody is Map &&
            crossBody['data'] is Map &&
            (crossBody['data'] as Map)['diagnosis_summary'] is List)
        ? ((crossBody['data'] as Map)['diagnosis_summary'] as List)
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList()
        : const <Map<String, dynamic>>[];

    final entries = <TreatmentMappingEntry>[];
    for (final row in rawDiag) {
      entries.addAll(_parseMappingRow(row));
    }
    return PatientMappingFetchResult(
      entries: entries.reversed.toList(),
      isSameBranch: false,
    );
  }

  Future<void> storeTreatmentMappings({
    required int patientId,
    required List<DraftDiagnosisItem> items,
    int? doctorId,
  }) async {
    final payload = items.map((e) => e.toPatientTreatmentJson()).toList();
    final res = await _api.post(
      ApiEndpoints.storeTreatmentPlanMapping,
      data: {
        'patient_id': patientId,
        if (doctorId != null && doctorId > 0) 'doctor_id': doctorId,
        'patient_treatment': payload,
      },
    );
    final body = res.data;
    if (body is Map && body['status'] == false) {
      throw Exception(ApiServices.extractErrorMessage(body));
    }
  }

  Future<void> updateTreatmentMapping({
    required int id,
    required int patientId,
    required String status,
    required Map<String, dynamic> updatedPatientTreatment,
    int? doctorId,
  }) async {
    final res = await _api.put(
      ApiEndpoints.updateTreatmentPlanMapping,
      data: {
        'id': id,
        'patient_id': patientId,
        if (doctorId != null && doctorId > 0) 'doctor_id': doctorId,
        'status': status,
        'patient_treatment': updatedPatientTreatment,
      },
    );
    final body = res.data;
    if (body is Map && body['status'] == false) {
      throw Exception(ApiServices.extractErrorMessage(body));
    }
  }

  Future<void> deleteTreatmentMapping(int id) async {
    final res = await _api.delete(
      ApiEndpoints.deleteTreatmentPlanMapping,
      data: {'id': '$id'},
    );
    final body = res.data;
    if (body is Map && body['status'] == false) {
      throw Exception(ApiServices.extractErrorMessage(body));
    }
  }

  Future<List<Map<String, dynamic>>> fetchActiveDoctors() async {
    final res = await _api.get(ApiEndpoints.getDoctorList);
    return _extractList(res.data)
        .where((d) => d['status'] == null || '${d['status']}' == '1')
        .toList();
  }

  Future<Map<String, dynamic>?> fetchDoctorSchedule(int doctorId) async {
    try {
      final res = await _api.get(
        ApiEndpoints.doctorSchedule.replaceAll('{id}', '$doctorId'),
      );
      final body = res.data;
      if (body is Map && body['status'] == true) {
        return Map<String, dynamic>.from(body);
      }
    } catch (_) {}
    return null;
  }

  /// Validates doctor leaves, working days, hours, and breaks against selected slot.
  static String? validateDoctorSlot({
    required Map<String, dynamic>? schedule,
    required DateTime date,
    required int hour,
    required int minute,
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selectedDay = DateTime(date.year, date.month, date.day);
    if (selectedDay.isBefore(today)) {
      return 'Cannot book an appointment for a past date.';
    }
    if (selectedDay == today) {
      final slotMinutes = hour * 60 + minute;
      final nowMinutes = now.hour * 60 + now.minute;
      if (slotMinutes < nowMinutes) {
        return 'Cannot book an appointment for a past time today.';
      }
    }
    if (schedule == null) return null;

    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    final leaves = schedule['leaves'];
    if (leaves is List) {
      for (final l in leaves.whereType<Map>()) {
        if ('${l['date'] ?? ''}'.startsWith(dateStr)) {
          final reason = (l['reason'] ?? 'Not available').toString();
          return 'Doctor is on leave on $dateStr ($reason).';
        }
      }
    }

    final dayName = DateFormat('EEEE').format(date);
    final weekMap = schedule['schedule'];
    if (weekMap is Map && weekMap[dayName] is Map) {
      final daySched = Map<String, dynamic>.from(weekMap[dayName] as Map);
      if (daySched['isWorking'] == false) {
        return 'Doctor is not available on ${dayName}s.';
      }
      final start = (daySched['startTime'] ?? '').toString();
      final end = (daySched['endTime'] ?? '').toString();
      final hhmm =
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
      if (start.isNotEmpty && end.isNotEmpty) {
        if (hhmm.compareTo(start) < 0 || hhmm.compareTo(end) > 0) {
          return 'Doctor working hours on $dayName are $start to $end.';
        }
      }
      final breaks = daySched['breaks'];
      if (breaks is List) {
        for (final b in breaks.whereType<Map>()) {
          final bStart = (b['startTime'] ?? '').toString();
          final bEnd = (b['endTime'] ?? '').toString();
          if (bStart.isNotEmpty &&
              bEnd.isNotEmpty &&
              hhmm.compareTo(bStart) >= 0 &&
              hhmm.compareTo(bEnd) <= 0) {
            return 'Doctor is on a break between $bStart and $bEnd.';
          }
        }
      }
    }
    return null;
  }

  Future<void> bookTreatmentAppointment({
    required int patientId,
    required int doctorId,
    required String treatmentId,
    required int serviceId,
    required DateTime date,
    required int hour,
    required int minute,
    String? toothId,
    String? treatmentName,
  }) async {
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    final hhmm =
        '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    final time12h = DateFormat('h:mm a')
        .format(DateTime(2000, 1, 1, hour, minute))
        .toLowerCase();

    final res = await _api.post(
      ApiEndpoints.storeAppointment,
      data: {
        'patient_id': '$patientId',
        'doctor_id': '$doctorId',
        'treatment_id': treatmentId,
        'service_id': serviceId,
        'appointment_date': '$dateStr $hhmm:00',
        'appointment_time': time12h,
        if (toothId != null && toothId.isNotEmpty) 'tooth_id': toothId,
        if (treatmentName != null && treatmentName.isNotEmpty)
          'treatment_name': treatmentName,
      },
    );
    final body = res.data;
    if (body is Map && body['status'] == false) {
      throw Exception(ApiServices.extractErrorMessage(body));
    }
  }

  Future<List<WebTreatmentPaymentItem>> fetchPaymentTransactions(
    int patientId,
  ) async {
    final res = await _api.post(
      ApiEndpoints.listPaymentTrans,
      data: {'patient_id': patientId},
    );
    return extractTreatmentPayments(res.data);
  }

  /// Records a clinic payment (initial, partial installment, or discount update)
  /// directly via `/store_payment_trans` matching `PaymentController.php`.
  Future<void> recordClinicPayment({
    required int patientId,
    required String date,
    required int appointmentId,
    required double paidAmt,
    required double balance,
    required double alreadyPaid,
    String? paymentMode,
    String? treatmentId,
    int? serviceId,
    String? discountType,
    String? discount,
    double? discountAmt,
    double? walletCreditUsed,
    int? applyMembershipId,
    String? applyBenefitName,
    String status = 'Completed',
  }) async {
    final res = await _api.post(
      ApiEndpoints.storePaymentTrans,
      data: {
        'patient_id': patientId,
        'date': date,
        'appointment_id': [appointmentId],
        if (treatmentId != null && treatmentId.isNotEmpty)
          'treatment_id': treatmentId,
        if (serviceId != null) 'service_id': serviceId,
        if (discountType != null && discountType.isNotEmpty)
          'discount_type': discountType,
        if (discount != null && discount.isNotEmpty) 'discount': discount,
        if (discountAmt != null) 'discount_amt': discountAmt,
        'already_paid': alreadyPaid,
        'paid_amt': paidAmt,
        if (paidAmt > 0 && paymentMode != null) 'payment_mode': paymentMode,
        if (walletCreditUsed != null && walletCreditUsed > 0)
          'wallet_credit_used': walletCreditUsed,
        if (applyMembershipId != null && applyMembershipId > 0)
          'apply_membership_id': applyMembershipId,
        if (applyBenefitName != null && applyBenefitName.isNotEmpty)
          'apply_benefit_name': applyBenefitName,
        'balance': balance < 0 ? 0 : balance,
        'status': status,
      },
    );
    final body = res.data;
    if (body is Map && body['status'] == false) {
      throw Exception(ApiServices.extractErrorMessage(body));
    }
  }

  List<TreatmentMappingEntry> _parseMappingRow(Map<String, dynamic> row) {
    final rawPt = row['patient_treatment'];
    dynamic decoded;
    if (rawPt is String && rawPt.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(rawPt);
      } catch (_) {}
    } else if (rawPt is Map || rawPt is List) {
      decoded = rawPt;
    }

    final list = <Map<String, dynamic>>[];
    if (decoded is List) {
      for (final item in decoded.whereType<Map>()) {
        list.add(Map<String, dynamic>.from(item));
      }
    } else if (decoded is Map) {
      list.add(Map<String, dynamic>.from(decoded));
    } else {
      list.add({
        'type': row['type'] ?? 'general',
        'tooth': row['tooth'] ?? '',
        'problem': {
          'id': row['diagnosis_id'] ?? row['problem_id'],
          'name': row['diagnosis_name'] ?? row['problem_name'] ?? 'Treatment',
        },
        'itemsPr': row['treatment_methods'] is List
            ? row['treatment_methods']
            : (row['treatment_method'] != null
                  ? [
                      {
                        'mname': row['treatment_method'],
                        'price': row['price'] ?? 0,
                      },
                    ]
                  : const []),
      });
    }

    final results = <TreatmentMappingEntry>[];
    for (final pt in list) {
      final probMap = pt['problem'] is Map
          ? Map<String, dynamic>.from(pt['problem'] as Map)
          : <String, dynamic>{};
      final plansRaw = pt['items'] is List ? pt['items'] as List : const [];
      final procsRaw = pt['itemsP'] is List ? pt['itemsP'] as List : const [];
      final methodsRaw = pt['itemsPr'] is List
          ? pt['itemsPr'] as List
          : const [];

      final methods = methodsRaw
          .whereType<Map>()
          .map(
            (m) => TreatmentMethodOption.fromJson(Map<String, dynamic>.from(m)),
          )
          .toList();

      final explicitTotal = _toDouble(pt['discountPrice']);
      final summedTotal = methods.fold<double>(0, (s, m) => s + m.price);
      final totalPrice = (explicitTotal != null && explicitTotal > 0)
          ? explicitTotal
          : summedTotal;

      results.add(
        TreatmentMappingEntry(
          id: _toInt(row['id']) ?? 0,
          treatmentId: (row['treatment_id'] ?? '').toString(),
          patientId: _toInt(row['patient_id']) ?? 0,
          doctorId: _toInt(row['doctor_id']),
          status: (row['status'] ?? 'waiting').toString(),
          createdAt: (row['created_at'] ?? '').toString(),
          type: (pt['type'] ?? 'general').toString(),
          tooth: (pt['tooth'] ?? '').toString(),
          problemName: (probMap['name'] ?? 'Dental Treatment').toString(),
          problemId: _toInt(probMap['id']),
          planNames: plansRaw
              .whereType<Map>()
              .map((p) => (p['name'] ?? p['treatment_plan'] ?? '').toString())
              .where((s) => s.isNotEmpty)
              .toList(),
          procedureNames: procsRaw
              .whereType<Map>()
              .map(
                (p) =>
                    (p['sname'] ?? p['treatment_procedure'] ?? '').toString(),
              )
              .where((s) => s.isNotEmpty)
              .toList(),
          methods: methods,
          totalPrice: totalPrice,
          clinicalChart: pt['clinical_chart'] is Map
              ? ToothClinicalRecord.fromJson(
                  Map<String, dynamic>.from(pt['clinical_chart'] as Map),
                )
              : null,
          rawPatientTreatment: pt,
        ),
      );
    }
    return results;
  }

  static List<Map<String, dynamic>> _extractList(dynamic body) {
    if (body is List) {
      return body.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    if (body is Map && body['data'] is List) {
      return (body['data'] as List)
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
    }
    return const [];
  }
}

int? _toInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is double) return value.round();
  return int.tryParse(value.toString().trim());
}

double? _toDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().trim());
}
