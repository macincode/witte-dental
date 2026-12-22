import 'package:hive/hive.dart';
import 'package:witte_dental_pms/features/auth/data/models/settings_access_model.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';

part 'admin_login_response.g.dart';

@HiveType(typeId: 0)
class AdminLoginResponse extends HiveObject {
  AdminLoginResponse({
    required this.message,
    this.success,
    this.status,
    this.userType,
    this.data,
    this.token,
    this.settingsAccess,
    this.isOwner,
    this.needsBusinessSetup,
    this.autoSelectMemberId,
    // Non-Hive fields
    this.businesses,
    this.currentBusiness,
    this.currentHospital,
    this.membersList,
    this.rawUserData,
  });

  factory AdminLoginResponse.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    User? parsedUser;
    Map<String, dynamic>? rawUserMap;
    if (rawData is Map<String, dynamic>) {
      if (rawData['user'] is Map<String, dynamic>) {
        rawUserMap = Map<String, dynamic>.from(
          rawData['user'] as Map<String, dynamic>,
        );
        parsedUser = User.fromJson(rawUserMap);
      } else {
        rawUserMap = Map<String, dynamic>.from(rawData);
        parsedUser = User.fromJson(rawData);
      }
    }

    return AdminLoginResponse(
      success: json['success'] as bool?,
      status: json['status'] as bool?,
      message: (json['message'] ?? '').toString(),
      userType: json['user_type']?.toString(),
      data: parsedUser,
      token: json['token']?.toString(),
      settingsAccess: json['settings_access'] is Map<String, dynamic>
          ? SettingsAccess.fromJson(
              json['settings_access'] as Map<String, dynamic>,
            )
          : null,
      isOwner: json['is_owner'] as bool?,
      needsBusinessSetup: json['needs_business_setup'] as bool?,
      autoSelectMemberId: json['auto_select_member_id'] is int
          ? json['auto_select_member_id'] as int
          : int.tryParse(json['auto_select_member_id']?.toString() ?? ''),
      businesses: json['businesses'] as List<dynamic>?,
      currentBusiness: json['current_business'],
      currentHospital: json['current_hospital'],
      membersList: json['members_list'] as List<dynamic>?,
      rawUserData: rawUserMap,
    );
  }

  @HiveField(0)
  final bool? success;

  @HiveField(1)
  final bool? status;

  @HiveField(2)
  final String message;

  @HiveField(3)
  final String? userType;

  @HiveField(4)
  final User? data;

  @HiveField(5)
  final String? token;

  @HiveField(6)
  final SettingsAccess? settingsAccess;

  @HiveField(7)
  final bool? isOwner;

  @HiveField(8)
  final bool? needsBusinessSetup;

  @HiveField(9)
  final int? autoSelectMemberId;

  // Non-Hive fields for API compatibility
  final List<dynamic>? businesses;
  final dynamic currentBusiness;
  final dynamic currentHospital;
  final List<dynamic>? membersList;
  final Map<String, dynamic>? rawUserData;

  bool get isSuccess => (success ?? false) || (status ?? false);

  AdminLoginResponse copyWith({User? data}) {
    return AdminLoginResponse(
      success: success,
      status: status,
      message: message,
      userType: userType,
      data: data ?? this.data,
      token: token,
      settingsAccess: settingsAccess,
      isOwner: isOwner,
      needsBusinessSetup: needsBusinessSetup,
      autoSelectMemberId: autoSelectMemberId,
      businesses: businesses,
      currentBusiness: currentBusiness,
      currentHospital: currentHospital,
      membersList: membersList,
      rawUserData: rawUserData,
    );
  }
}
