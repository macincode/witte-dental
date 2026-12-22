import 'package:hive/hive.dart';

part 'user_model.g.dart';

@HiveType(typeId: 1)
class User extends HiveObject {
  User({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.roleId,
    this.staffCategoryId,
    this.staffCategoryName,
    this.hospitalId,
    this.globalPatientId,
    this.patientRegNo,
    this.image,
    this.rolePermissions = const [],
    this.permissions = const [],
  });

  factory User.fromJson(Map<String, dynamic> json) {
    final firstName = (json['first_name'] ?? '').toString().trim();
    final surname = (json['surname'] ?? '').toString().trim();
    final combined = '$firstName $surname'.trim();
    final rawName = (json['name'] ?? '').toString().trim();
    final resolvedName = rawName.isNotEmpty
        ? rawName
        : (combined.isNotEmpty
              ? combined
              : (json['email'] ?? 'User').toString());

    return User(
      id: _toInt(json['id']) ?? 0,
      name: resolvedName,
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      roleId: _toInt(json['role_id']) ?? 0,
      staffCategoryId: _toInt(json['staff_category_id']),
      staffCategoryName: (json['staff_category_name'] ?? json['staff_category'])
          ?.toString(),
      hospitalId: _toInt(json['hospital_id']),
      globalPatientId: json['global_patient_id']?.toString(),
      patientRegNo: json['patient_reg_no']?.toString(),
      image: json['image']?.toString(),
      rolePermissions: _toStringList(json['role_permissions']),
      permissions: _toStringList(json['permissions']),
    );
  }

  static int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  static List<String> _toStringList(dynamic value) => value is List
      ? value.map((item) => item.toString()).toSet().toList()
      : const [];

  @HiveField(0)
  final int id;

  @HiveField(1)
  final String name;

  @HiveField(2)
  final String email;

  @HiveField(3)
  final String phone;

  @HiveField(4)
  final int roleId;

  @HiveField(5)
  final int? staffCategoryId;

  @HiveField(6)
  final String? staffCategoryName;

  @HiveField(7)
  final int? hospitalId;

  @HiveField(8)
  final String? globalPatientId;

  @HiveField(9)
  final String? patientRegNo;

  @HiveField(10)
  final String? image;

  @HiveField(11)
  final List<String> rolePermissions;

  @HiveField(12)
  final List<String> permissions;

  User copyWith({
    String? name,
    String? email,
    String? phone,
    String? image,
    String? globalPatientId,
    String? patientRegNo,
    String? staffCategoryName,
  }) {
    return User(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      roleId: roleId,
      staffCategoryId: staffCategoryId,
      staffCategoryName: staffCategoryName ?? this.staffCategoryName,
      hospitalId: hospitalId,
      globalPatientId: globalPatientId ?? this.globalPatientId,
      patientRegNo: patientRegNo ?? this.patientRegNo,
      image: image ?? this.image,
      rolePermissions: rolePermissions,
      permissions: permissions,
    );
  }
}
