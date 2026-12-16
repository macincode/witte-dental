import 'dart:io';

import 'package:dio/dio.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';

class DicomApiService {
  DicomApiService(this._apiService);
  final ApiServices _apiService;

  Future<Map<String, dynamic>> uploadDicomFile(
    File dicomFile,
    dynamic patientId,
    String studyDescription, {
    String modality = 'OT',
    String? studyDate,
  }) async {
    final filename = dicomFile.path.split(Platform.pathSeparator).last;
    final formData = FormData.fromMap({
      'dicom_file': await MultipartFile.fromFile(
        dicomFile.path,
        filename: filename.isNotEmpty ? filename : 'scan.dcm',
      ),
      'patient_id': patientId,
      'study_description': studyDescription,
      'modality': modality,
      'study_date':
          studyDate ?? DateTime.now().toIso8601String().split('T').first,
    });

    final res = await _apiService.post(
      ApiEndpoints.uploadDicomFile,
      data: formData,
    );
    if (res.data is Map) {
      return Map<String, dynamic>.from(res.data as Map);
    }
    return const {'status': true};
  }

  Future<dynamic> getPatientDicomFiles(dynamic patientId) async {
    final res = await _apiService.get(
      ApiEndpoints.getPatientDicomFiles.replaceFirst(
        '{id}',
        patientId.toString(),
      ),
    );
    return res.data;
  }

  Future<dynamic> getDicomFileDetails(int fileId) async {
    final res = await _apiService.get(
      ApiEndpoints.getDicomFileDetails.replaceFirst('{id}', fileId.toString()),
    );
    return res.data;
  }

  Future<void> saveDicomAnnotations(Map<String, dynamic> annotationData) async {
    await _apiService.post(
      ApiEndpoints.saveDicomAnnotations,
      data: annotationData,
    );
  }
}
