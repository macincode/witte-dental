import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_staff_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

class StafflistManagement extends StatefulWidget {
  const StafflistManagement({super.key});

  @override
  State<StafflistManagement> createState() => _StafflistManagementState();
}

class _StafflistManagementState extends State<StafflistManagement> {
  final AdminStaffController _staffController = Get.put(AdminStaffController());
  final TextEditingController _searchController = TextEditingController();
  final RxString _searchQuery = ''.obs;
  final RxString _selectedCategory = 'All'.obs;
  int? _statusFilter;
  bool _showCategoryBar = false;
  String _screenTitle = 'Staff List';

  static const List<String> _defaultRoleNames = [
    'Admin',
    'Clinical Assistant',
    'Laboratory',
    'Radiology',
    'Pharmacist',
    'Auditor',
    'Maid',
  ];

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map) {
      if (args['title'] is String && (args['title'] as String).isNotEmpty) {
        _screenTitle = args['title'] as String;
      }
      if (args['statusFilter'] is int) {
        _statusFilter = args['statusFilter'] as int;
      }
      if (args['showCategories'] == true) {
        _showCategoryBar = true;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _staffController
        ..getStaffListData()
        ..loadStaffCategories();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openStaffDetail(BuildContext context, Map<String, dynamic> s) {
    final name = (s['name'] ?? '${s['first_name'] ?? ''} ${s['surname'] ?? ''}')
        .toString()
        .trim();
    final isActive = s['status'] == 1;

    HospitalDetailSheet.show(
      context,
      title: name.isNotEmpty ? name : 'Staff Member',
      subtitle: (s['staff_category'] ?? 'Staff').toString(),
      badge: isActive ? 'Active' : 'Inactive',
      icon: Icons.badge_rounded,
      fields: [
        HospitalDetailField(
          label: 'Employee Number',
          value: (s['employee_number'] ?? 'N/A').toString(),
          icon: Icons.confirmation_number_outlined,
        ),
        HospitalDetailField(
          label: 'Mobile Number',
          value: (s['phone'] ?? '').toString(),
          icon: Icons.phone_rounded,
        ),
        HospitalDetailField(
          label: 'Email Address',
          value: (s['email'] ?? '').toString(),
          icon: Icons.email_outlined,
        ),
        HospitalDetailField(
          label: 'Qualification',
          value: (s['qualification'] ?? '').toString(),
          icon: Icons.school_outlined,
        ),
        HospitalDetailField(
          label: 'Aadhar Number',
          value: (s['aadhar_number'] ?? '').toString(),
          icon: Icons.credit_card_outlined,
        ),
      ],
      actions: [
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            AddStaffHelper.addStaffSheet(context, staffData: s);
          },
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('Edit Staff'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Text(_screenTitle),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
        actions: [
          AppBarActionButton(
            tooltip: _showCategoryBar
                ? 'Hide Role Categories'
                : 'Filter by Role Category',
            icon: _showCategoryBar
                ? Icons.category_rounded
                : Icons.category_outlined,
            isAccent: _showCategoryBar,
            onPressed: () {
              HapticUtils.selection();
              setState(() => _showCategoryBar = !_showCategoryBar);
            },
          ),
          const SizedBox(width: 6),
          // Preserved Refresh action for reuse:
          // AppBarActionButton(
          //   icon: Icons.refresh_rounded,
          //   tooltip: 'Refresh',
          //   onPressed: () {
          //     HapticUtils.light();
          //     _staffController.getStaffListData();
          //   },
          // ),
          // const SizedBox(width: 6),
          AppBarActionButton(
            icon: Icons.person_add_rounded,
            tooltip: 'Add Staff',
            isAccent: true,
            onPressed: () {
              HapticUtils.light();
              AddStaffHelper.addStaffSheet(context);
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: HospitalSearchField(
                    controller: _searchController,
                    hintText: 'Search by staff name, phone, category...',
                    onChanged: (val) => _searchQuery.value = val,
                  ),
                ),
                const SizedBox(width: 8),
                Obx(() {
                  final apiCats = _staffController.staffCategories
                      .map(
                        (c) =>
                            (c['category_name'] ??
                                    c['title'] ??
                                    c['name'] ??
                                    c['staff_category'] ??
                                    '')
                                .toString()
                                .trim(),
                      )
                      .where((c) => c.isNotEmpty);
                  final cats = <String>{
                    'All',
                    ..._defaultRoleNames,
                    ...apiCats,
                    ..._staffController.adminStaffList
                        .map((s) => (s['staff_category'] ?? '').toString())
                        .where((c) => c.isNotEmpty),
                  }.toList();
                  return PopupMenuButton<String>(
                    icon: Icon(
                      Icons.tune,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    onSelected: (val) => _selectedCategory.value = val,
                    itemBuilder: (_) => cats
                        .map(
                          (c) =>
                              PopupMenuItem<String>(value: c, child: Text(c)),
                        )
                        .toList(),
                  );
                }),
              ],
            ),
          ),
          if (_showCategoryBar || _selectedCategory.value != 'All')
            Obx(() {
              final apiCats = _staffController.staffCategories
                  .map(
                    (c) =>
                        (c['category_name'] ??
                                c['title'] ??
                                c['name'] ??
                                c['staff_category'] ??
                                '')
                            .toString()
                            .trim(),
                  )
                  .where((c) => c.isNotEmpty);
              final roles = <String>{
                'All',
                ..._defaultRoleNames,
                ...apiCats,
                ..._staffController.adminStaffList
                    .map((s) => (s['staff_category'] ?? '').toString().trim())
                    .where((c) => c.isNotEmpty),
              }.toList();

              int countFor(String role) {
                final base = _statusFilter == null
                    ? _staffController.adminStaffList
                    : _staffController.adminStaffList
                          .where((s) => (s as Map)['status'] == _statusFilter)
                          .toList();
                if (role == 'All') return base.length;
                return base
                    .where(
                      (s) =>
                          ((s as Map)['staff_category'] ?? '').toString() ==
                          role,
                    )
                    .length;
              }

              return SizedBox(
                height: 46,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 4,
                  ),
                  itemCount: roles.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final role = roles[idx];
                    final selected = _selectedCategory.value == role;
                    return ChoiceChip(
                      label: Text('$role (${countFor(role)})'),
                      selected: selected,
                      onSelected: (_) => _selectedCategory.value = role,
                    );
                  },
                ),
              );
            }),
          Expanded(
            child: Obx(() {
              if (_staffController.isLoading.value &&
                  _staffController.adminStaffList.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              final query = _searchQuery.value.toLowerCase();
              final categoryFilter = _selectedCategory.value;
              final filtered = _staffController.adminStaffList.where((staff) {
                final map = staff as Map;
                final matchesStatus =
                    _statusFilter == null || map['status'] == _statusFilter;
                final name =
                    (map['name'] ??
                            '${map['first_name'] ?? ''} ${map['surname'] ?? ''}')
                        .toString()
                        .toLowerCase();
                final phone = (map['phone'] ?? '').toString().toLowerCase();
                final cat = (map['staff_category'] ?? '').toString();
                final matchesQuery =
                    query.isEmpty ||
                    name.contains(query) ||
                    phone.contains(query) ||
                    cat.toLowerCase().contains(query);
                final matchesCat =
                    categoryFilter == 'All' || cat == categoryFilter;
                return matchesStatus && matchesQuery && matchesCat;
              }).toList();

              if (filtered.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.people_outline,
                        size: 48,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No staff members found',
                        style: TextStyle(color: Colors.grey[500]),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: _staffController.getStaffListData,
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 8,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final staff = Map<String, dynamic>.from(
                      filtered[index] as Map,
                    );
                    final staffName =
                        (staff['name'] ??
                                '${staff['first_name'] ?? ''} ${staff['surname'] ?? ''}')
                            .toString()
                            .trim();
                    final category = (staff['staff_category'] ?? 'Staff')
                        .toString();
                    final phone = (staff['phone'] ?? '').toString();
                    final email = (staff['email'] ?? '').toString();
                    final empNo = (staff['employee_number'] ?? 'N/A')
                        .toString();
                    final isActive = staff['status'] == 1;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: cardColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: borderColor),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            HapticUtils.light();
                            _openStaffDetail(context, staff);
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: scheme.primary.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        staffName.isNotEmpty
                                            ? staffName[0].toUpperCase()
                                            : 'S',
                                        style: TextStyle(
                                          color: scheme.primary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            staffName,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          Text(
                                            '$category • $empNo',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    HospitalStatusBadge(
                                      label: isActive ? 'Active' : 'Inactive',
                                      color: isActive
                                          ? AppTheme.successColor
                                          : AppTheme.warningColor,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Phone: $phone  •  Email: $email',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.tonalIcon(
                                        style: FilledButton.styleFrom(
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                        onPressed: () {
                                          HapticUtils.light();
                                          AddStaffHelper.addStaffSheet(
                                            context,
                                            staffData: staff,
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.edit_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('Edit'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () {
                                          HapticUtils.medium();
                                          final id =
                                              int.tryParse(
                                                staff['id']?.toString() ?? '',
                                              ) ??
                                              0;
                                          if (id > 0) {
                                            _staffController.deleteStaffData(
                                              id,
                                            );
                                          }
                                        },
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: scheme.error,
                                          side: BorderSide(
                                            color: scheme.error.withValues(
                                              alpha: 0.35,
                                            ),
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('Delete'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class AddStaffHelper {
  static Future<void> addStaffSheet(
    BuildContext context, {
    Map<String, dynamic>? staffData,
  }) {
    final staffController = Get.put(AdminStaffController());
    if (staffController.staffCategories.isEmpty) {
      staffController.loadStaffCategories();
    }

    final firstNameController = TextEditingController(
      text: (staffData?['first_name'] ?? staffData?['name'] ?? '').toString(),
    );
    final surnameController = TextEditingController(
      text: (staffData?['surname'] ?? '').toString(),
    );
    final phoneController = TextEditingController(
      text: (staffData?['phone'] ?? '').toString(),
    );
    final emailController = TextEditingController(
      text: (staffData?['email'] ?? '').toString(),
    );
    final aadharController = TextEditingController(
      text: (staffData?['aadhar_number'] ?? '').toString(),
    );
    final ageController = TextEditingController(
      text: staffData?['age']?.toString() ?? '',
    );
    final dobController = TextEditingController(
      text: (staffData?['dob'] ?? '').toString(),
    );
    final qualificationController = TextEditingController(
      text: (staffData?['qualification'] ?? '').toString(),
    );
    final addressController = TextEditingController(
      text: (staffData?['address'] ?? '').toString(),
    );
    final passwordController = TextEditingController();
    final confirmPasswordController = TextEditingController();

    var selectedCategoryId =
        int.tryParse(staffData?['staff_category_id']?.toString() ?? '') ?? 2;
    var selectedGender = (staffData?['gender'] ?? 'Male').toString();
    var submitting = false;

    final hostTheme = Theme.of(context);
    final hostPureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        hostTheme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final sheetColor = hostPureDark
        ? AppTheme.pureDarkSurfaceColor
        : hostTheme.colorScheme.surface;

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            height: MediaQuery.of(ctx).size.height * 0.85,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: sheetColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: hostPureDark
                  ? const Border(
                      top: BorderSide(color: AppTheme.pureDarkBorderColor),
                    )
                  : null,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      staffData != null ? 'Update Staff' : 'Add Staff Member',
                      style: Theme.of(ctx).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        TextField(
                          controller: firstNameController,
                          decoration: const InputDecoration(
                            labelText: 'First Name *',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: surnameController,
                          decoration: const InputDecoration(
                            labelText: 'Surname',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Obx(() {
                          final categories = staffController.staffCategories;
                          const fallback = <Map<String, dynamic>>[
                            {'id': 1, 'name': 'Admin'},
                            {'id': 2, 'name': 'Clinical Assistant'},
                            {'id': 3, 'name': 'Laboratory'},
                            {'id': 4, 'name': 'Radiology'},
                            {'id': 5, 'name': 'Pharmacist'},
                            {'id': 6, 'name': 'Auditor'},
                            {'id': 7, 'name': 'Maid'},
                          ];
                          final items = categories.isNotEmpty
                              ? categories
                                    .whereType<Map>()
                                    .map(Map<String, dynamic>.from)
                                    .toList()
                              : fallback;
                          final validCategoryValue =
                              items.any(
                                (c) =>
                                    int.tryParse(c['id'].toString()) ==
                                    selectedCategoryId,
                              )
                              ? selectedCategoryId
                              : int.tryParse(items.first['id'].toString());
                          if (validCategoryValue != null &&
                              validCategoryValue != selectedCategoryId) {
                            selectedCategoryId = validCategoryValue;
                          }
                          return DropdownButtonFormField<int>(
                            isExpanded: true,
                            initialValue: validCategoryValue,
                            decoration: const InputDecoration(
                              labelText: 'Staff Category *',
                            ),
                            items: items
                                .map(
                                  (c) => DropdownMenuItem<int>(
                                    value:
                                        int.tryParse(c['id'].toString()) ?? 2,
                                    child: Text(
                                      (c['name'] ?? c['category_name'] ?? '')
                                          .toString(),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() => selectedCategoryId = val);
                              }
                            },
                          );
                        }),
                        const SizedBox(height: 10),
                        TextField(
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          maxLength: 10,
                          decoration: const InputDecoration(
                            labelText: 'Phone (10 digits) *',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email *',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: aadharController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(12),
                          ],
                          maxLength: 12,
                          decoration: const InputDecoration(
                            labelText: 'Aadhaar Number (12 digits) *',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: ageController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(3),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Age *',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: dobController,
                                readOnly: true,
                                decoration: const InputDecoration(
                                  labelText: 'DOB (YYYY-MM-DD)',
                                  suffixIcon: Icon(
                                    Icons.calendar_today_rounded,
                                    size: 18,
                                  ),
                                ),
                                onTap: () async {
                                  final initial =
                                      DateTime.tryParse(
                                        dobController.text.trim(),
                                      ) ??
                                      DateTime(1995);
                                  final now = DateTime.now();
                                  final pickedDate = await showDatePicker(
                                    context: ctx,
                                    initialDate: initial.isAfter(now)
                                        ? now
                                        : initial,
                                    firstDate: DateTime(1900),
                                    lastDate: now,
                                  );
                                  if (pickedDate != null) {
                                    final computedAge =
                                        AppConstants.calculateAgeFromDob(
                                          pickedDate,
                                        );
                                    setModalState(() {
                                      dobController.text =
                                          '${pickedDate.year}-${pickedDate.month.toString().padLeft(2, '0')}-${pickedDate.day.toString().padLeft(2, '0')}';
                                      ageController.text = '$computedAge';
                                    });
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue:
                              [
                                'Male',
                                'Female',
                                'Other',
                              ].contains(selectedGender)
                              ? selectedGender
                              : 'Male',
                          decoration: const InputDecoration(
                            labelText: 'Gender',
                          ),
                          items: const ['Male', 'Female', 'Other']
                              .map(
                                (g) => DropdownMenuItem<String>(
                                  value: g,
                                  child: Text(g),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setModalState(() => selectedGender = val);
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: qualificationController,
                          decoration: const InputDecoration(
                            labelText: 'Qualification',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: addressController,
                          decoration: const InputDecoration(
                            labelText: 'Address',
                          ),
                        ),
                        if (staffData == null) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: passwordController,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Password *',
                              helperText:
                                  '6-16 chars, 1 uppercase, 1 number, 1 symbol',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: confirmPasswordController,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Confirm Password *',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            final phoneErr = AppConstants.validateFixedDigits(
                              phoneController.text,
                              length: 10,
                              label: 'Mobile number',
                            );
                            if (phoneErr != null) {
                              Get.snackbar(
                                'Validation Error',
                                phoneErr,
                                snackPosition: SnackPosition.BOTTOM,
                              );
                              return;
                            }
                            final aadharErr = AppConstants.validateFixedDigits(
                              aadharController.text,
                              length: 12,
                              label: 'Aadhaar number',
                            );
                            if (aadharErr != null) {
                              Get.snackbar(
                                'Validation Error',
                                aadharErr,
                                snackPosition: SnackPosition.BOTTOM,
                              );
                              return;
                            }
                            if (staffData == null) {
                              final pwErr = AppConstants.validateStrongPassword(
                                passwordController.text,
                              );
                              if (pwErr != null) {
                                Get.snackbar(
                                  'Password Error',
                                  pwErr,
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                                return;
                              }
                            }

                            setModalState(() => submitting = true);
                            final fullName =
                                '${firstNameController.text.trim()} ${surnameController.text.trim()}'
                                    .trim();
                            final payload = <String, dynamic>{
                              if (staffData != null) 'id': staffData['id'],
                              'name': fullName,
                              'first_name': firstNameController.text.trim(),
                              'surname': surnameController.text.trim(),
                              'staff_category_id': selectedCategoryId,
                              'phone': phoneController.text.trim(),
                              'email': emailController.text.trim(),
                              'aadhar_number': aadharController.text.trim(),
                              'age':
                                  int.tryParse(ageController.text.trim()) ?? 0,
                              if (dobController.text.trim().isNotEmpty)
                                'dob': dobController.text.trim(),
                              'gender': selectedGender,
                              'qualification': qualificationController.text
                                  .trim(),
                              'address': addressController.text.trim(),
                              if (staffData == null) ...{
                                'password': passwordController.text,
                                'confirm_password':
                                    confirmPasswordController.text,
                              },
                            };

                            final ok = staffData != null
                                ? await staffController.updateStaffData(payload)
                                : await staffController.addStaffData(payload);
                            if (ok && ctx.mounted) {
                              Navigator.pop(ctx);
                            } else if (ctx.mounted) {
                              setModalState(() => submitting = false);
                            }
                          },
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(staffData != null ? 'Update' : 'Submit'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
