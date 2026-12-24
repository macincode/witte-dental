import 'dart:async';

import 'package:dio/dio.dart' show Options;
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/services/firebase_service.dart';
import 'package:witte_dental_pms/core/services/local_notification_service.dart';
import 'package:witte_dental_pms/core/services/security_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/admin_login_response.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/admin_dashboard_response.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/hospital_dashboard_response.dart';

import '../../../../core/constants/app_constants.dart';

class AuthController extends GetxController {
  AuthController(this._authRepository);
  final AuthRepository _authRepository;

  final Rx<AdminLoginResponse?> _authResponse = Rx<AdminLoginResponse?>(null);
  final Rx<AdminDashboardResponse?> _adminDashboard =
      Rx<AdminDashboardResponse?>(null);
  final Rx<HospitalDashboardResponse?> _hospitalDashboard =
      Rx<HospitalDashboardResponse?>(null);
  final Rx<Map<String, dynamic>?> _currentBusiness = Rx<Map<String, dynamic>?>(
    null,
  );
  final Rx<Map<String, dynamic>?> _currentHospital = Rx<Map<String, dynamic>?>(
    null,
  );
  final RxList<dynamic> _businesses = <dynamic>[].obs;
  final RxList<dynamic> _patientMembers = <dynamic>[].obs;
  final Rx<Map<String, dynamic>?> _selectedMember = Rx<Map<String, dynamic>?>(
    null,
  );
  final Rx<Map<String, dynamic>> _userProfile = Rx<Map<String, dynamic>>(
    <String, dynamic>{},
  );
  final RxBool _isLoading = false.obs;
  final RxString _errorMessage = ''.obs;
  final RxInt hospitalSwitchVersion = 0.obs;
  final Rx<Map<String, dynamic>> _localization = Rx<Map<String, dynamic>>({
    'currency_code': 'INR',
    'currency_symbol': '₹',
    'tax_label': 'GST',
    'default_tax_rate': 0,
    'tax_calculation_mode': 'inclusive',
    'indian_healthcare_gst_rules': true,
    'default_pharmacy_gst_rate': 5,
    'cosmetic_gst_rate': 18,
    'tax_registration_no': '',
    'date_format': 'DD/MM/YYYY',
    'invoice_prefix': 'INV',
    'rtl_enabled': false,
  });

  User? get currentUser => _authResponse.value?.data;
  Map<String, dynamic>? get currentBusiness => _currentBusiness.value;
  Map<String, dynamic>? get currentHospital => _currentHospital.value;
  Map<String, dynamic> get localization => _localization.value;
  String get currencySymbol =>
      (_localization.value['currency_symbol'] ?? '₹').toString();
  String get currencyCode =>
      (_localization.value['currency_code'] ?? 'INR').toString();
  String get taxLabel => (_localization.value['tax_label'] ?? 'GST').toString();
  double get defaultTaxRate =>
      double.tryParse('${_localization.value['default_tax_rate'] ?? 0}') ?? 0;
  String get taxCalculationMode =>
      (_localization.value['tax_calculation_mode'] ?? 'inclusive').toString() ==
          'exclusive'
      ? 'exclusive'
      : 'inclusive';
  bool get indianHealthcareGstRules =>
      _localization.value['indian_healthcare_gst_rules'] != false;
  double get defaultPharmacyGstRate =>
      double.tryParse(
        '${_localization.value['default_pharmacy_gst_rate'] ?? 5}',
      ) ??
      5.0;
  double get cosmeticGstRate =>
      double.tryParse('${_localization.value['cosmetic_gst_rate'] ?? 18}') ??
      18.0;

  String formatMoney(dynamic value) {
    final numVal = value is num
        ? value.toDouble()
        : (double.tryParse('${value ?? 0}') ?? 0);
    final sym = currencySymbol;
    final spacer = sym.length > 2 && !sym.endsWith(' ') ? ' ' : '';
    if (numVal == numVal.roundToDouble()) {
      return '$sym$spacer${numVal.toInt()}';
    }
    return '$sym$spacer${numVal.toStringAsFixed(2)}';
  }

  List<dynamic>? get businesses => _businesses;
  List<dynamic> get patientMembers => _patientMembers;
  Map<String, dynamic>? get selectedMember => _selectedMember.value;
  Map<String, dynamic> get userProfile => _userProfile.value;

  /// Active profile image for the signed-in user (or selected family member
  /// for patients), falling back across cached profile & login user.
  String? get activeProfileImage {
    if (isPatient && _selectedMember.value != null) {
      final memberImg = (_selectedMember.value!['image'] ?? '')
          .toString()
          .trim();
      if (memberImg.isNotEmpty && memberImg.toLowerCase() != 'null') {
        return memberImg;
      }
    }
    final profImg = (_userProfile.value['image'] ?? '').toString().trim();
    if (profImg.isNotEmpty && profImg.toLowerCase() != 'null') {
      return profImg;
    }
    final userImg = (currentUser?.image ?? '').trim();
    if (userImg.isNotEmpty && userImg.toLowerCase() != 'null') {
      return userImg;
    }
    return null;
  }
  String? get userType => _authResponse.value?.userType;
  String? get token => _authResponse.value?.token;
  AdminDashboardResponse? get adminDashboard => _adminDashboard.value;
  HospitalDashboardResponse? get hospitalDashboard => _hospitalDashboard.value;
  bool get isLoading => _isLoading.value;
  String get errorMessage => _errorMessage.value;
  bool get isLoggedIn => _authRepository.isLoggedIn();

  // RBAC getters aligned with backend EnsureRoleAccess & frontend routeAccess
  int get roleId => currentUser?.roleId ?? 0;
  int? get staffCategoryId => currentUser?.staffCategoryId;
  String get staffCategoryName => currentUser?.staffCategoryName ?? '';
  int? get effectiveStaffCategoryId =>
      AppConstants.resolveStaffCategoryId(staffCategoryId, staffCategoryName);
  bool get isOwner => _authResponse.value?.isOwner ?? false;
  bool get isSuperAdmin => roleId == AppConstants.roleIdSuperAdmin;
  bool get isAdmin => roleId == AppConstants.roleIdAdmin;
  bool get isAdminStaff =>
      roleId == AppConstants.roleIdStaff &&
      effectiveStaffCategoryId == AppConstants.staffCategoryAdmin;
  bool get isDoctor => roleId == AppConstants.roleIdDoctor;
  bool get isStaff => roleId == AppConstants.roleIdStaff;
  bool get isPatient => roleId == AppConstants.roleIdPatient;

  bool hasModuleAccess(String module) {
    if (isSuperAdmin || isAdmin) return true;
    final user = currentUser;
    if (user == null) return false;
    final roleAllowed =
        user.rolePermissions.contains('*') ||
        user.rolePermissions.contains(module);
    if (!roleAllowed) return false;
    if (!isStaff || isAdminStaff) return true;
    return user.permissions.contains('*') || user.permissions.contains(module);
  }

  int? get activeBusinessId {
    final bizId = _currentBusiness.value?['id'];
    if (bizId != null) return int.tryParse(bizId.toString());
    if (_businesses.isNotEmpty && _businesses.first is Map) {
      return int.tryParse((_businesses.first as Map)['id']?.toString() ?? '');
    }
    return null;
  }

  int? get activeHospitalId {
    final hospId = _currentHospital.value?['id'];
    if (hospId != null) return int.tryParse(hospId.toString());
    return currentUser?.hospitalId;
  }

  List<Map<String, dynamic>> get availableHospitals {
    final biz = _currentBusiness.value;
    if (biz != null && biz['hospitals'] is List) {
      return (biz['hospitals'] as List)
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .where((h) => h['has_access'] != false)
          .toList();
    }
    return [];
  }

  bool hasAccess(
    List<int> allowedRoles, {
    List<int>? staffCategories,
    bool ownerOnly = false,
  }) {
    if (roleId == 0 || !allowedRoles.contains(roleId)) {
      return false;
    }
    if (roleId == AppConstants.roleIdStaff &&
        staffCategories != null &&
        staffCategories.isNotEmpty) {
      final resolvedCat = effectiveStaffCategoryId;
      if (resolvedCat == null || !staffCategories.contains(resolvedCat)) {
        return false;
      }
    }
    if (ownerOnly && !isOwner) {
      return false;
    }
    return true;
  }

  void checkAuthStatus() {
    final authResponse = _authRepository.getAuthResponse();
    if (authResponse != null && authResponse.token != null) {
      _authResponse.value = authResponse;
      final savedBusinesses = _authRepository.getSavedBusinesses();
      if (savedBusinesses != null) {
        _businesses.assignAll(savedBusinesses);
      } else if (authResponse.businesses != null) {
        _businesses.assignAll(authResponse.businesses!);
      }

      final savedBiz = _authRepository.getSavedBusiness();
      if (savedBiz != null) {
        _currentBusiness.value = savedBiz;
      } else if (authResponse.currentBusiness is Map) {
        _currentBusiness.value = Map<String, dynamic>.from(
          authResponse.currentBusiness as Map,
        );
      }

      final savedHosp = _authRepository.getSavedHospital();
      if (savedHosp != null) {
        _currentHospital.value = savedHosp;
      } else if (authResponse.currentHospital is Map) {
        _currentHospital.value = Map<String, dynamic>.from(
          authResponse.currentHospital as Map,
        );
      }

      final savedMembers = _authRepository.getSavedMembers();
      if (savedMembers != null) {
        _patientMembers.assignAll(savedMembers);
      } else if (authResponse.membersList != null) {
        _patientMembers.assignAll(authResponse.membersList!);
      }

      final savedProfile = _authRepository.getSavedUserProfile();
      if (savedProfile != null) {
        _userProfile.value = savedProfile;
      } else if (authResponse.data != null) {
        _userProfile.value = _baseProfileFromUser(authResponse.data!);
      }

      _selectedMember.value = _authRepository.getSavedSelectedMember();
      if (_selectedMember.value == null && _patientMembers.isNotEmpty) {
        final first = _patientMembers.first;
        if (first is Map) {
          _selectedMember.value = Map<String, dynamic>.from(first);
        }
      }
      unawaited(
        FirebaseService.syncDeviceRegistration(
          requestPermissionIfNeeded: false,
        ),
      );
      final cachedLoc = HiveService.getSetting<Map>('branch_localization');
      if (cachedLoc != null) {
        _localization.value = Map<String, dynamic>.from(cachedLoc);
      }
      unawaited(refreshBranchLocalization());
    }
  }

  Future<void> refreshBranchLocalization() async {
    try {
      if (!Get.isRegistered<ApiServices>()) return;
      final api = Get.find<ApiServices>();
      final res = await api.get(
        ApiEndpoints.localizationSettings,
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      final body = res.data;
      if (body is Map && body['data'] is Map) {
        final merged = Map<String, dynamic>.from(body['data'] as Map);
        _localization.value = merged;
        await HiveService.saveSetting('branch_localization', merged);
      }
    } catch (_) {}
  }

  /// Unified login using /api/enhanced/login
  Future<bool> enhancedLogin({
    required String identifier,
    required String password,
    String? expectedMode, // 'staff' or 'patient'
    int? memberId,
    Map<String, dynamic>? selectedMember,
  }) async {
    try {
      _isLoading.value = true;
      _errorMessage.value = '';

      var response = await _authRepository.enhancedLogin(
        identifier,
        password,
        memberId: memberId,
        persist: false,
      );

      // Compatibility fallback: if a primary patient member has no dedicated
      // member-level password in `members`, retry against `users.password`.
      if (!response.isSuccess && memberId != null) {
        final hasDedicatedPassword =
            selectedMember != null &&
            (selectedMember['password']?.toString().isNotEmpty ?? false);
        if (!hasDedicatedPassword) {
          response = await _authRepository.enhancedLogin(
            identifier,
            password,
            persist: false,
          );
        }
      }

      if (!response.isSuccess ||
          response.data == null ||
          response.token == null) {
        _errorMessage.value = response.message.isNotEmpty
            ? response.message
            : 'Invalid credentials';
        return false;
      }

      final loggedRoleId = response.data!.roleId;
      if (expectedMode == 'staff' &&
          loggedRoleId == AppConstants.roleIdPatient) {
        _errorMessage.value =
            'This is a Patient account. Please switch to Patient Login.';
        return false;
      }
      if (expectedMode == 'patient' &&
          loggedRoleId != AppConstants.roleIdPatient) {
        _errorMessage.value =
            'This is a Staff/Admin account. Please switch to Staff Login.';
        return false;
      }

      await _applyLoginResponse(response, selectedMember: selectedMember);
      if (Get.isRegistered<SecurityService>()) {
        Get.find<SecurityService>().unlockAfterFreshLogin();
      }
      unawaited(FirebaseService.syncDeviceRegistration());
      navigateBasedOnRole(loggedRoleId, userType: response.userType);
      return true;
    } catch (e) {
      _errorMessage.value = 'Login failed: $e';
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  Future<Map<String, dynamic>> checkPatientMobile(String phone) async {
    try {
      _isLoading.value = true;
      _errorMessage.value = '';
      final res = await _authRepository.checkPatientMobile(phone);
      if (res['status'] != true) {
        _errorMessage.value = (res['message'] ?? 'Mobile number not found')
            .toString();
      }
      return res;
    } catch (e) {
      _errorMessage.value = 'Failed to verify mobile number: $e';
      return {'status': false, 'message': _errorMessage.value};
    } finally {
      _isLoading.value = false;
    }
  }

  Future<void> _applyLoginResponse(
    AdminLoginResponse response, {
    Map<String, dynamic>? selectedMember,
  }) async {
    _authResponse.value = response;

    if (response.businesses != null) {
      _businesses.assignAll(response.businesses!);
    } else {
      _businesses.clear();
    }

    if (response.currentBusiness is Map) {
      _currentBusiness.value = Map<String, dynamic>.from(
        response.currentBusiness as Map,
      );
    } else if (_businesses.isNotEmpty && _businesses.first is Map) {
      _currentBusiness.value = Map<String, dynamic>.from(
        _businesses.first as Map,
      );
    } else {
      _currentBusiness.value = null;
    }

    if (response.currentHospital is Map) {
      _currentHospital.value = Map<String, dynamic>.from(
        response.currentHospital as Map,
      );
    } else if (_currentBusiness.value?['hospitals'] is List &&
        (_currentBusiness.value!['hospitals'] as List).isNotEmpty) {
      final list = _currentBusiness.value!['hospitals'] as List;
      final first = list.firstWhere(
        (h) => h is Map && h['has_access'] != false,
        orElse: () => list.first,
      );
      if (first is Map) {
        _currentHospital.value = Map<String, dynamic>.from(first);
      }
    } else {
      _currentHospital.value = null;
    }

    if (response.membersList != null) {
      _patientMembers.assignAll(response.membersList!);
    } else {
      _patientMembers.clear();
    }

    var resolvedMember = selectedMember;
    if (resolvedMember == null &&
        response.autoSelectMemberId != null &&
        _patientMembers.isNotEmpty) {
      final match = _patientMembers.firstWhereOrNull(
        (m) => m is Map && m['id'] == response.autoSelectMemberId,
      );
      if (match is Map) {
        resolvedMember = Map<String, dynamic>.from(match);
      }
    }
    if (resolvedMember == null && _patientMembers.isNotEmpty) {
      final first = _patientMembers.first;
      if (first is Map) {
        resolvedMember = Map<String, dynamic>.from(first);
      }
    }
    _selectedMember.value = resolvedMember;

    final initialProfile = <String, dynamic>{
      if (response.data != null) ..._baseProfileFromUser(response.data!),
      if (response.rawUserData != null) ...response.rawUserData!,
    };
    _userProfile.value = initialProfile;

    await _authRepository.saveAuthResponse(response);
    await _authRepository.saveUserProfile(initialProfile);
    await _authRepository.saveTenantContext(
      businesses: _businesses.toList(),
      currentBusiness: _currentBusiness.value,
      currentHospital: _currentHospital.value,
      membersList: _patientMembers.toList(),
      selectedMember: _selectedMember.value,
    );
    unawaited(refreshBranchLocalization());
  }

  Future<void> selectPatientMember(Map<String, dynamic> member) async {
    _selectedMember.value = Map<String, dynamic>.from(member);
    await _authRepository.saveTenantContext(
      selectedMember: _selectedMember.value,
    );
  }

  Map<String, dynamic> _baseProfileFromUser(User user) {
    return <String, dynamic>{
      'id': user.id,
      'name': user.name,
      'email': user.email,
      'phone': user.phone,
      'role_id': user.roleId,
      if (user.staffCategoryId != null)
        'staff_category_id': user.staffCategoryId,
      if (user.staffCategoryName != null)
        'staff_category_name': user.staffCategoryName,
      if (user.hospitalId != null) 'hospital_id': user.hospitalId,
      if (user.globalPatientId != null)
        'global_patient_id': user.globalPatientId,
      if (user.patientRegNo != null) 'patient_reg_no': user.patientRegNo,
      if (user.image != null) 'image': user.image,
    };
  }

  /// Refreshes the authenticated user's full profile from `/api/user` and
  /// caches it locally for reactive display across drawer, dashboards & profile.
  Future<Map<String, dynamic>> fetchCurrentUserProfile() async {
    final user = currentUser;
    if (user == null || !Get.isRegistered<ApiServices>()) {
      return _userProfile.value;
    }

    try {
      final res = await Get.find<ApiServices>().get(
        ApiEndpoints.currentUser,
        options: Options(extra: const {'suppressErrorPage': true}),
      );
      final body = res.data;
      Map<String, dynamic>? fetched;
      if (body is Map) {
        if (body['data'] is Map) {
          fetched = Map<String, dynamic>.from(body['data'] as Map);
        } else if (body['id'] != null) {
          fetched = Map<String, dynamic>.from(body);
        }
      }
      if (fetched != null) {
        await updateCurrentUserProfile(fetched);
      }
    } catch (_) {}
    return _userProfile.value;
  }

  /// Updates the reactive user profile, `User` model, and Hive cache after
  /// fetching or saving profile edits.
  Future<void> updateCurrentUserProfile(Map<String, dynamic> updated) async {
    final merged = <String, dynamic>{
      if (currentUser != null) ..._baseProfileFromUser(currentUser!),
      ..._userProfile.value,
      ...updated,
    };

    final firstName = (merged['first_name'] ?? '').toString().trim();
    final surname = (merged['surname'] ?? '').toString().trim();
    final combinedName = '$firstName $surname'.trim();
    final rawName = (merged['name'] ?? '').toString().trim();
    final resolvedName = combinedName.isNotEmpty
        ? combinedName
        : (rawName.isNotEmpty ? rawName : (currentUser?.name ?? 'User'));
    merged['name'] = resolvedName;

    _userProfile.value = merged;
    await _authRepository.saveUserProfile(merged);

    final authRes = _authResponse.value;
    if (authRes != null && authRes.data != null) {
      final newImage = merged.containsKey('image')
          ? (merged['image']?.toString() ?? '')
          : authRes.data!.image;
      final newEmail = (merged['email'] ?? '').toString().trim();
      final newPhone = (merged['phone'] ?? '').toString().trim();
      final updatedUser = authRes.data!.copyWith(
        name: resolvedName,
        email: newEmail.isNotEmpty ? newEmail : authRes.data!.email,
        phone: newPhone.isNotEmpty ? newPhone : authRes.data!.phone,
        image: newImage,
      );
      final updatedAuth = authRes.copyWith(data: updatedUser);
      _authResponse.value = updatedAuth;
      await _authRepository.saveAuthResponse(updatedAuth);
    }

    if (isPatient) {
      final targetId = updated['id']?.toString();
      if (_selectedMember.value != null &&
          (targetId == null ||
              targetId == _selectedMember.value!['id']?.toString())) {
        final nextMember = <String, dynamic>{
          ..._selectedMember.value!,
          ...updated,
        };
        _selectedMember.value = nextMember;
        await _authRepository.saveTenantContext(selectedMember: nextMember);
      }
      if (targetId != null && _patientMembers.isNotEmpty) {
        final nextList = _patientMembers.map((m) {
          if (m is Map && m['id']?.toString() == targetId) {
            return <String, dynamic>{...Map<String, dynamic>.from(m), ...updated};
          }
          return m;
        }).toList();
        _patientMembers.assignAll(nextList);
        await _authRepository.saveTenantContext(membersList: nextList);
      }
    }
  }

  Future<bool> switchHospital(Map<String, dynamic> hospital) async {
    final hospId = int.tryParse(hospital['id']?.toString() ?? '');
    if (hospId == null) return false;
    Map<String, dynamic>? switchedHospitalData;
    try {
      final res = await _authRepository.switchHospital(hospId);
      final ok =
          res['success'] == true ||
          res['status'] == true ||
          (res['data'] is Map && (res['data'] as Map)['hospital'] is Map);
      if (!ok || res['error'] != null) {
        final msg = ApiServices.extractErrorMessage(res);
        Get.snackbar(
          'Branch Switch Denied',
          msg.isNotEmpty ? msg : 'You do not have access to this branch.',
          snackPosition: SnackPosition.BOTTOM,
        );
        return false;
      }
      final data = res['data'];
      if (data is Map && data['hospital'] is Map) {
        switchedHospitalData = Map<String, dynamic>.from(
          data['hospital'] as Map,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Branch Switch Denied',
        'Unable to switch branch: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    _currentHospital.value = {
      ...Map<String, dynamic>.from(hospital),
      ...?switchedHospitalData,
    };
    _hospitalDashboard.value = null;
    await _authRepository.saveTenantContext(
      currentHospital: _currentHospital.value,
    );
    hospitalSwitchVersion.value++;
    unawaited(refreshBranchLocalization());
    unawaited(loadAdminDashboard());
    return true;
  }

  // Legacy login methods preserved for compatibility
  Future<void> superAdminLogin(String email, String password) async {
    await enhancedLogin(
      identifier: email,
      password: password,
      expectedMode: 'staff',
    );
  }

  Future<void> businessAdminLogin(String email, String password) async {
    await enhancedLogin(
      identifier: email,
      password: password,
      expectedMode: 'staff',
    );
  }

  Future<void> staffLogin(String email, String password) async {
    await enhancedLogin(identifier: email, password: password);
  }

  // Load Admin Dashboard
  Future<void> loadAdminDashboard() async {
    try {
      _isLoading.value = true;
      _errorMessage.value = '';
      final businessId = (activeBusinessId ?? 1).toString();
      final response = await _authRepository.getAdminDashboard(businessId);
      _adminDashboard.value = response;
    } catch (e) {
      _errorMessage.value = 'Failed to load admin dashboard: $e';
    } finally {
      _isLoading.value = false;
    }
  }

  // Load Hospital Dashboard without mutating admin dashboard state
  Future<HospitalDashboardResponse> loadHospitalDashboard(
    int hospitalId, {
    String? month,
  }) async {
    final response = await _authRepository.getHospitalDashboard(
      hospitalId,
      month: month,
    );
    _hospitalDashboard.value = response;
    return response;
  }

  String getDashboardRouteForCurrentUser() {
    if (roleId > 0) {
      switch (roleId) {
        case AppConstants.roleIdSuperAdmin:
          return AppConstants.superAdminDashboard;
        case AppConstants.roleIdAdmin:
          return AppConstants.adminHomeScreen;
        case AppConstants.roleIdDoctor:
          return AppConstants.doctorDashboard;
        case AppConstants.roleIdStaff:
          return AppConstants.staffDashboard;
        case AppConstants.roleIdPatient:
          return AppConstants.patientDashboard;
      }
    }
    return AppConstants.loginRoute;
  }

  void navigateBasedOnRole(int roleId, {String? userType}) {
    switch (roleId) {
      case AppConstants.roleIdSuperAdmin:
        Get.offAllNamed(AppConstants.superAdminDashboard);
        break;
      case AppConstants.roleIdAdmin:
        Get.offAllNamed(AppConstants.adminHomeScreen);
        break;
      case AppConstants.roleIdDoctor:
        Get.offAllNamed(AppConstants.doctorDashboard);
        break;
      case AppConstants.roleIdStaff:
        Get.offAllNamed(AppConstants.staffDashboard);
        break;
      case AppConstants.roleIdPatient:
        Get.offAllNamed(AppConstants.patientDashboard);
        break;
      default:
        navigateBasedOnUserType(userType);
        return;
    }
    Future.microtask(FirebaseService.consumePendingNotification);
  }

  void navigateBasedOnUserType(String? userType) {
    switch (userType) {
      case 'superadmin':
        Get.offAllNamed(AppConstants.superAdminDashboard);
        break;
      case 'admin':
        Get.offAllNamed(AppConstants.adminHomeScreen);
        break;
      case 'doctor':
        Get.offAllNamed(AppConstants.doctorDashboard);
        break;
      case 'staff':
        Get.offAllNamed(AppConstants.staffDashboard);
        break;
      case 'patient':
        Get.offAllNamed(AppConstants.patientDashboard);
        break;
      default:
        Get.offAllNamed(AppConstants.loginRoute);
        return;
    }
    Future.microtask(FirebaseService.consumePendingNotification);
  }

  String getRoleFromRoleId(int roleId) {
    switch (roleId) {
      case 1:
        return AppConstants.roleSuperAdmin;
      case 2:
        return AppConstants.roleAdmin;
      case 3:
        return AppConstants.roleDoctor;
      case 4:
        return AppConstants.roleStaff;
      case 5:
        return AppConstants.rolePatient;
      default:
        return 'user';
    }
  }

  Future<void> logout() async {
    final authToken = token;
    final deviceToken = FirebaseService.currentOrSavedDeviceToken;
    final businessId = activeBusinessId;
    final hospitalId = activeHospitalId;
    final authHeaders = <String, dynamic>{
      if (authToken != null && authToken.isNotEmpty)
        'Authorization': 'Bearer $authToken',
      if (businessId != null) 'X-Business-ID': businessId.toString(),
      if (hospitalId != null) 'X-Hospital-ID': hospitalId.toString(),
    };

    try {
      FirebaseService.resetSessionRegistration();
      _authResponse.value = null;
      _adminDashboard.value = null;
      _hospitalDashboard.value = null;
      _currentBusiness.value = null;
      _currentHospital.value = null;
      _businesses.clear();
      _patientMembers.clear();
      _selectedMember.value = null;
      _userProfile.value = <String, dynamic>{};
      _isLoading.value = false;
      if (Get.isRegistered<SecurityService>()) {
        Get.find<SecurityService>().unlockAfterFreshLogin();
      }
      await Future.wait([
        LocalNotificationService.cancelAll().catchError((_) {}),
        HiveService.clearAllData().catchError((_) {}),
      ]);
    } catch (_) {
      // Continue navigation to login
    }

    unawaited(Get.offAllNamed(AppConstants.loginRoute));

    if (authHeaders.containsKey('Authorization')) {
      unawaited(
        Future.wait([
          FirebaseService.unregisterDeviceToken(
            tokenOverride: deviceToken,
            authHeaders: authHeaders,
          ),
          _authRepository.revokeRemoteSession(
            deviceToken: deviceToken,
            headers: authHeaders,
          ),
        ]),
      );
    }
  }

  Future<bool> deleteAccount(String password, {String? reason}) async {
    try {
      _isLoading.value = true;
      final res = await _authRepository.deleteAccount(password, reason: reason);
      final ok = res['status'] == true;
      if (!ok) {
        Get.snackbar(
          'Account Deletion Failed',
          (res['message'] ?? 'Unable to delete account.').toString(),
          snackPosition: SnackPosition.BOTTOM,
        );
        return false;
      }
      await FirebaseService.unregisterDeviceToken(unregisterMessaging: true);
      await LocalNotificationService.cancelAll();
      await HiveService.clearAllData();
      _authResponse.value = null;
      _adminDashboard.value = null;
      _hospitalDashboard.value = null;
      _currentBusiness.value = null;
      _currentHospital.value = null;
      _businesses.clear();
      _patientMembers.clear();
      _selectedMember.value = null;
      _userProfile.value = <String, dynamic>{};
      if (Get.isRegistered<SecurityService>()) {
        final security = Get.find<SecurityService>();
        await security.setBiometricEnabled(false);
        security.unlockAfterFreshLogin();
      }
      unawaited(Get.offAllNamed(AppConstants.loginRoute));
      Get.snackbar(
        'Account Deleted',
        (res['message'] ?? 'Your account has been deleted.').toString(),
        snackPosition: SnackPosition.BOTTOM,
      );
      return true;
    } catch (e) {
      Get.snackbar(
        'Error',
        'Account deletion failed: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    } finally {
      _isLoading.value = false;
    }
  }

  void clearError() {
    _errorMessage.value = '';
  }
}
