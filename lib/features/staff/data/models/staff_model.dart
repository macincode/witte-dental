class StaffListResponse {
  StaffListResponse({
    required this.status,
    required this.message,
    required this.data,
  });

  factory StaffListResponse.fromJson(Map<String, dynamic> json) {
    return StaffListResponse(
      status: json['status'] == true,
      message: (json['message'] ?? '').toString(),
      data:
          (json['data'] as List?)
              ?.whereType<Map>()
              .map((e) => Staff.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          [],
    );
  }

  final bool status;
  final String message;
  final List<Staff> data;
}

class Staff {
  Staff({
    required this.id,
    required this.staffCategory,
    required this.staffCategoryId,
    required this.qualification,
    required this.employeeNumber,
    required this.aadharNumber,
    required this.roleId,
    required this.roleName,
    required this.firstName,
    required this.surname,
    required this.email,
    required this.phone,
    required this.dob,
    required this.age,
    required this.gender,
    required this.image,
    required this.address,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Staff.fromJson(Map<String, dynamic> json) {
    return Staff(
      id: _toInt(json['id']) ?? 0,
      staffCategory: (json['staff_category'] ?? '').toString(),
      staffCategoryId: _toInt(json['staff_category_id']) ?? 0,
      qualification: (json['qualification'] ?? '').toString(),
      employeeNumber: json['employee_number'],
      aadharNumber: json['aadhar_number'],
      roleId: _toInt(json['role_id']) ?? 0,
      roleName: (json['role_name'] ?? '').toString(),
      firstName: (json['first_name'] ?? json['name'] ?? '').toString(),
      surname: (json['surname'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      dob: (json['dob'] ?? '').toString(),
      age: _toInt(json['age']) ?? 0,
      gender: (json['gender'] ?? '').toString(),
      image: (json['image'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      status: _toInt(json['status']) ?? 0,
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  static int? _toInt(dynamic val) {
    if (val == null) return null;
    if (val is int) return val;
    return int.tryParse(val.toString());
  }

  final int id;
  final String staffCategory;
  final int staffCategoryId;
  final String qualification;
  final dynamic employeeNumber;
  final dynamic aadharNumber;
  final int roleId;
  final String roleName;
  final String firstName;
  final String surname;
  final String email;
  final String phone;
  final String dob;
  final int age;
  final String gender;
  final String image;
  final String address;
  final int status;
  final String createdAt;
  final String updatedAt;

  String get fullName => '$firstName $surname'.trim();
}
