import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';

class PharmacyApiService {
  PharmacyApiService(this._apiService);
  final ApiServices _apiService;

  Future<List<dynamic>> getPharmacyList() async {
    final res = await _apiService.get(ApiEndpoints.getPharmacyList);
    if (res.data is Map && res.data['data'] is List) {
      return res.data['data'] as List<dynamic>;
    }
    return [];
  }

  Future<Map<String, dynamic>> addPharmacyItem(
    Map<String, dynamic> itemData,
  ) async {
    final res = await _apiService.post(
      ApiEndpoints.storePharmacyItem,
      data: itemData,
    );
    if (res.data is Map<String, dynamic>) {
      final map = res.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to add pharmacy item',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> updatePharmacyItem(
    Map<String, dynamic> itemData,
  ) async {
    final res = await _apiService.put(
      ApiEndpoints.updatePharmacyItem,
      data: itemData,
    );
    if (res.data is Map<String, dynamic>) {
      final map = res.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to update pharmacy item',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> deletePharmacyItem(int id) async {
    final res = await _apiService.delete(
      ApiEndpoints.deletePharmacyItem,
      data: {'id': id},
    );
    if (res.data is Map<String, dynamic>) {
      return res.data as Map<String, dynamic>;
    }
    throw Exception('Unexpected response format');
  }

  Future<List<dynamic>> getPharmacyCategories() async {
    final res = await _apiService.get(ApiEndpoints.getPharmacyCategories);
    if (res.data is Map && res.data['data'] is List) {
      return res.data['data'] as List<dynamic>;
    }
    return [];
  }

  Future<void> addPharmacyCategory(String name, String description) async {
    await _apiService.post(
      ApiEndpoints.storePharmacyCategory,
      data: {'name': name, 'description': description},
    );
  }
}
