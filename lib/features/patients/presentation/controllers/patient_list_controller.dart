import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/services/dio_service.dart';
import '../../data/api/patient_api_service.dart';
import '../../data/models/patient_model.dart';

class PatientListController extends GetxController {
  final PatientApiService _apiService = PatientApiService(
    Get.find<ApiServices>(),
  );

  final RxList<Patient> patients = <Patient>[].obs;
  final RxList<Patient> filteredPatients = <Patient>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxString searchQuery = ''.obs;
  final RxString selectedGender = 'All'.obs;
  final RxBool isGridView = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadPatients();
  }

  Future<void> loadPatients() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final response = await _apiService.getPatientList();
      patients.value = response.data;
      applyFilters();
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  void searchPatients(String query) {
    searchQuery.value = query;
    applyFilters();
  }

  void filterByGender(String gender) {
    selectedGender.value = gender;
    applyFilters();
  }

  void toggleViewMode() {
    isGridView.value = !isGridView.value;
  }

  void applyFilters() {
    final filtered = patients.where((patient) {
      final matchesSearch =
          searchQuery.value.isEmpty ||
          patient.fullName.toLowerCase().contains(
            searchQuery.value.toLowerCase(),
          ) ||
          patient.phone.contains(searchQuery.value);

      final matchesGender =
          selectedGender.value == 'All' ||
          patient.gender == selectedGender.value;

      return matchesSearch && matchesGender;
    }).toList();

    filteredPatients.value = filtered;
  }

  void search(String query) {
    searchQuery.value = query;
    applyFilters();
  }

  void showFilterDialog(BuildContext context) {
    const genders = ['All', 'Male', 'Female', 'Other'];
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
                      'Filter Patients',
                      style: Theme.of(ctx).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        selectedGender.value = 'All';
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
                  children: genders
                      .map(
                        (g) => ChoiceChip(
                          label: Text(g),
                          selected: selectedGender.value == g,
                          onSelected: (_) => filterByGender(g),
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
