import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';

class InventoryApiService {
  InventoryApiService(this._apiService);
  final ApiServices _apiService;

  Future<List<dynamic>> getInventoryList() async {
    final res = await _apiService.get(ApiEndpoints.getInventoryList);
    if (res.data is Map && res.data['data'] is List) {
      return res.data['data'] as List<dynamic>;
    }
    return [];
  }

  Future<Map<String, dynamic>> addInventoryItem(
    Map<String, dynamic> itemData,
  ) async {
    final res = await _apiService.post(
      ApiEndpoints.storeInventoryItem,
      data: itemData,
    );
    if (res.data is Map<String, dynamic>) {
      final map = res.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(map, fallback: 'Failed to add item'),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> updateInventoryItem(
    Map<String, dynamic> itemData,
  ) async {
    final res = await _apiService.put(
      ApiEndpoints.updateInventoryItem,
      data: itemData,
    );
    if (res.data is Map<String, dynamic>) {
      final map = res.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(map, fallback: 'Failed to update item'),
      );
    }
    throw Exception('Unexpected response format');
  }

  Future<Map<String, dynamic>> deleteInventoryItem(int id) async {
    final res = await _apiService.delete(
      ApiEndpoints.deleteInventoryItem,
      data: {'id': id},
    );
    if (res.data is Map<String, dynamic>) {
      return res.data as Map<String, dynamic>;
    }
    throw Exception('Unexpected response format');
  }

  Future<List<dynamic>> getInventoryCategories() async {
    final res = await _apiService.get(ApiEndpoints.getInventoryCategories);
    if (res.data is Map && res.data['data'] is List) {
      return res.data['data'] as List<dynamic>;
    }
    return [];
  }

  Future<Map<String, dynamic>> addInventoryCategory(String name) async {
    final res = await _apiService.post(
      ApiEndpoints.storeInventoryCategory,
      data: {'name': name},
    );
    if (res.data is Map<String, dynamic>) {
      final map = res.data as Map<String, dynamic>;
      if (map['status'] == true) return map;
      throw Exception(
        ApiServices.extractErrorMessage(
          map,
          fallback: 'Failed to add inventory category',
        ),
      );
    }
    throw Exception('Unexpected response format');
  }
}
