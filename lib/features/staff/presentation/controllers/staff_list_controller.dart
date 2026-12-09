import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/services/dio_service.dart';
import '../../data/api/staff_api_service.dart';
import '../../data/models/staff_model.dart';

class StaffListController extends GetxController {
  final StaffApiService _apiService = StaffApiService(Get.find<ApiServices>());

  final RxList<Staff> staff = <Staff>[].obs;
  final RxList<Staff> filteredStaff = <Staff>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxString searchQuery = ''.obs;
  final RxString selectedGender = 'All'.obs;
  final RxString selectedCategory = 'All'.obs;
  final RxBool isGridView = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadStaff();
  }

  Future<void> loadStaff() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final response = await _apiService.getStaffList();
      staff.value = response.data;
      applyFilters();
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  void searchStaff(String query) {
    searchQuery.value = query;
    applyFilters();
  }

  void filterByGender(String gender) {
    selectedGender.value = gender;
    applyFilters();
  }

  void filterByCategory(String category) {
    selectedCategory.value = category;
    applyFilters();
  }

  void toggleViewMode() {
    isGridView.value = !isGridView.value;
  }

  void applyFilters() {
    final filtered = staff.where((staffMember) {
      final matchesSearch =
          searchQuery.value.isEmpty ||
          staffMember.fullName.toLowerCase().contains(
            searchQuery.value.toLowerCase(),
          ) ||
          staffMember.phone.contains(searchQuery.value);

      final matchesGender =
          selectedGender.value == 'All' ||
          staffMember.gender == selectedGender.value;

      final matchesCategory =
          selectedCategory.value == 'All' ||
          staffMember.staffCategory == selectedCategory.value;

      return matchesSearch && matchesGender && matchesCategory;
    }).toList();

    filteredStaff.value = filtered;
  }

  List<String> get genderOptions => ['All', 'Male', 'Female'];

  List<String> get categoryOptions {
    final categories = staff.map((s) => s.staffCategory).toSet().toList();
    return ['All', ...categories];
  }

  void search(String query) {
    searchQuery.value = query;
    applyFilters();
  }

  void showFilterDialog(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Obx(
            () => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'Filter Staff',
                      style: Theme.of(ctx).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        selectedGender.value = 'All';
                        selectedCategory.value = 'All';
                        applyFilters();
                      },
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Gender', style: Theme.of(ctx).textTheme.labelMedium),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: genderOptions
                      .map(
                        (g) => ChoiceChip(
                          label: Text(g),
                          selected: selectedGender.value == g,
                          onSelected: (_) => filterByGender(g),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),
                Text(
                  'Role Category',
                  style: Theme.of(ctx).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: categoryOptions
                      .map(
                        (c) => ChoiceChip(
                          label: Text(c),
                          selected: selectedCategory.value == c,
                          onSelected: (_) => filterByCategory(c),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void toggleView() {
    isGridView.value = !isGridView.value;
  }
}
