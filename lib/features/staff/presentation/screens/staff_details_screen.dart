import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

import '../../data/models/staff_model.dart';

class StaffDetailsScreen extends StatelessWidget {
  const StaffDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final staff = Get.arguments as Staff;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final primaryBlue = scheme.primary;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: ThemeAwareAppBar(
        title: staff.fullName,
        subtitle: staff.staffCategory,
        showDrawerLogo: true,
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Column(
          children: [
            _buildProfileHeader(
              context,
              staff: staff,
              cardColor: cardColor,
              borderColor: borderColor,
              isDark: isDark,
              pureDark: pureDark,
              primaryBlue: primaryBlue,
            ),
            const SizedBox(height: 16),
            _buildInfoCard(
              context,
              title: 'Personal Information',
              cardColor: cardColor,
              borderColor: borderColor,
              children: [
                _buildInfoRow(
                  context,
                  'Email',
                  staff.email,
                  Icons.email_outlined,
                ),
                _buildInfoRow(
                  context,
                  'Phone',
                  staff.phone,
                  Icons.phone_outlined,
                ),
                _buildInfoRow(
                  context,
                  'Date of Birth',
                  staff.dob,
                  Icons.cake_outlined,
                ),
                _buildInfoRow(
                  context,
                  'Age',
                  '${staff.age} years',
                  Icons.person_outline_rounded,
                ),
                _buildInfoRow(
                  context,
                  'Gender',
                  staff.gender,
                  staff.gender == 'Male'
                      ? Icons.male_rounded
                      : Icons.female_rounded,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildInfoCard(
              context,
              title: 'Professional Information',
              cardColor: cardColor,
              borderColor: borderColor,
              children: [
                _buildInfoRow(
                  context,
                  'Category',
                  staff.staffCategory,
                  Icons.work_outline_rounded,
                ),
                _buildInfoRow(
                  context,
                  'Qualification',
                  staff.qualification,
                  Icons.school_outlined,
                ),
                _buildInfoRow(
                  context,
                  'Address',
                  staff.address,
                  Icons.location_on_outlined,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildInfoCard(
              context,
              title: 'Account Information',
              cardColor: cardColor,
              borderColor: borderColor,
              children: [
                _buildInfoRow(
                  context,
                  'Staff ID',
                  '#${staff.id}',
                  Icons.badge_outlined,
                ),
                _buildInfoRow(
                  context,
                  'Category ID',
                  '#${staff.staffCategoryId}',
                  Icons.category_outlined,
                ),
                _buildInfoRow(
                  context,
                  'Status',
                  staff.status == 1 ? 'Active' : 'Inactive',
                  Icons.verified_user_outlined,
                ),
                _buildInfoRow(
                  context,
                  'Joined',
                  staff.createdAt.split(' ').first,
                  Icons.calendar_today_outlined,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader(
    BuildContext context, {
    required Staff staff,
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
    required bool pureDark,
    required Color primaryBlue,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 46,
            backgroundColor: primaryBlue.withValues(
              alpha: pureDark ? 0.22 : 0.12,
            ),
            child: staff.image.isNotEmpty
                ? ClipOval(
                    child: CachedNetworkImage(
                      imageUrl: staff.image,
                      width: 92,
                      height: 92,
                      fit: BoxFit.cover,
                      placeholder: (context, url) =>
                          const CircularProgressIndicator(),
                      errorWidget: (context, url, error) => Icon(
                        Icons.person_rounded,
                        size: 52,
                        color: primaryBlue,
                      ),
                    ),
                  )
                : Icon(Icons.person_rounded, size: 52, color: primaryBlue),
          ),
          const SizedBox(height: 14),
          Text(
            staff.fullName,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: primaryBlue.withValues(alpha: pureDark ? 0.2 : 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              staff.staffCategory,
              style: TextStyle(
                color: primaryBlue,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(
    BuildContext context, {
    required String title,
    required List<Widget> children,
    required Color cardColor,
    required Color borderColor,
  }) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: scheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value.isNotEmpty ? value : '-',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
