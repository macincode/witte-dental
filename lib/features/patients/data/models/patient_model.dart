class PatientListResponse {
  PatientListResponse({
    required this.status,
    required this.message,
    required this.data,
  });

  factory PatientListResponse.fromJson(Map<String, dynamic> json) {
    return PatientListResponse(
      status: json['status'] == true,
      message: (json['message'] ?? '').toString(),
      data:
          (json['data'] as List?)
              ?.whereType<Map>()
              .map((e) => Patient.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          [],
    );
  }

  final bool status;
  final String message;
  final List<Patient> data;
}

class Patient {
  Patient({
    required this.id,
    required this.userId,
    required this.firstName,
    required this.surname,
    required this.email,
    required this.phone,
    required this.dob,
    required this.age,
    required this.gender,
    required this.image,
    required this.address,
    required this.profession,
    required this.primaryContactName,
    required this.relationship,
    required this.status,
    required this.createdAt,
    this.globalPatientId,
    this.patientRegNo,
    this.patientType,
    this.aadharNumber,
    this.contactMobile,
    this.bloodGroup,
  });

  factory Patient.fromJson(Map<String, dynamic> json) {
    final rawBlood = (json['blood_group'] ?? json['bloodGroup'] ?? '')
        .toString()
        .trim();
    return Patient(
      id: _toInt(json['id']) ?? 0,
      userId: _toInt(json['user_id']) ?? 0,
      firstName: (json['first_name'] ?? json['name'] ?? '').toString(),
      surname: (json['surname'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      dob: (json['dob'] ?? '').toString(),
      age: _toInt(json['age']) ?? 0,
      gender: (json['gender'] ?? '').toString(),
      image: (json['image'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      profession: (json['profession'] ?? '').toString(),
      primaryContactName: (json['primary_contact_name'] ?? '').toString(),
      relationship: (json['relationship'] ?? '').toString(),
      status: _toInt(json['status']) ?? 0,
      createdAt: (json['created_at'] ?? '').toString(),
      globalPatientId: (json['global_patient_id'] ?? json['patient_unique_id'])
          ?.toString(),
      patientRegNo: json['patient_reg_no']?.toString(),
      patientType: json['patient_type']?.toString(),
      aadharNumber: json['aadhar_number']?.toString(),
      contactMobile: json['contact_mobile']?.toString(),
      bloodGroup: rawBlood.isEmpty || rawBlood.toLowerCase() == 'null'
          ? null
          : rawBlood,
    );
  }

  static int? _toInt(dynamic val) {
    if (val == null) return null;
    if (val is int) return val;
    return int.tryParse(val.toString());
  }

  final int id;
  final int userId;
  final String firstName;
  final String surname;
  final String email;
  final String phone;
  final String dob;
  final int age;
  final String gender;
  final String image;
  final String address;
  final String profession;
  final String primaryContactName;
  final String relationship;
  final int status;
  final String createdAt;
  final String? globalPatientId;
  final String? patientRegNo;
  final String? patientType;
  final String? aadharNumber;
  final String? contactMobile;
  final String? bloodGroup;

  String get fullName => '$firstName $surname'.trim();
}
