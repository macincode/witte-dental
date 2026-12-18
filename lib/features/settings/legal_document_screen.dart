import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/controllers/theme_controller.dart';
import '../../core/services/app_config.dart' as app_cfg;
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../shared/widgets/theme_aware_app_bar.dart';

enum LegalDocumentType { privacy, terms, deleteAccount }

class _LegalSectionData {
  const _LegalSectionData({
    required this.heading,
    required this.body,
    this.bullets = const [],
  });

  final String heading;
  final String body;
  final List<String> bullets;
}

class _LegalDocumentData {
  const _LegalDocumentData({
    required this.title,
    required this.badge,
    required this.updated,
    required this.summary,
    required this.externalUrl,
    required this.icon,
    required this.sections,
  });

  final String title;
  final String badge;
  final String updated;
  final String summary;
  final String externalUrl;
  final IconData icon;
  final List<_LegalSectionData> sections;
}

const Map<LegalDocumentType, _LegalDocumentData> _legalDocuments = {
  LegalDocumentType.privacy: _LegalDocumentData(
    title: 'Privacy Policy',
    badge: 'December 2026 • v2.4',
    updated: 'Effective Date: December 10, 2026 • Witte Dental PMS',
    summary: 'Explains how Witte Dental PMS (developed by Macincode Technologies) collects, safeguards, processes, and deletes clinic and patient data across web and mobile.',
    externalUrl: app_cfg.AppConfig.privacyPolicyUrl,
    icon: Icons.privacy_tip_outlined,
    sections: [
      _LegalSectionData(
        heading: '1. Scope & Data Controller Roles',
        body: 'Witte Dental PMS is a multi-branch dental practice management platform used by clinic administrators, dentists, clinical staff, and registered patients.',
        bullets: [
          'Dental Clinic / Hospital Tenant acts as the Data Controller for all patient clinical records, appointments, billing, and employee payroll records.',
          'Macincode Technologies acts as the Platform & Technology Processor on behalf of authorized clinic tenants.',
        ],
      ),
      _LegalSectionData(
        heading: '2. Information We Collect',
        body: 'We collect only the information required to operate dental healthcare workflows, user authentication, and clinic notifications:',
        bullets: [
          'Account & Identity Data: full name, email address, phone number, role, branch assignment, employee ID, and encrypted authentication credentials.',
          'Clinical & Operational Records: patient demographics, UHID/global IDs, dental history, treatment plans, prescriptions, medical reports, DICOM radiographs, lab cases, sterilization logs, and billing records.',
          'Payment Transaction Metadata: order IDs, payment status, and receipts processed by the clinic’s configured payment service. Full card numbers, CVV, or UPI PINs are never stored on Witte Dental servers.',
          'Device & Notification Diagnostics: Firebase Cloud Messaging (FCM) push tokens, app version, and anonymized Crashlytics stability telemetry.',
        ],
      ),
      _LegalSectionData(
        heading: '3. How Information Is Used',
        body: 'Collected data is used strictly for authorized clinic care and practice administration:',
        bullets: [
          'Managing patient registration, cross-branch UHID lookup, appointments, clinical charting, and digital prescriptions.',
          'Generating clinic invoices, online payment verification, inventory tracking, and employee salary payslips.',
          'Delivering appointment reminders, treatment follow-ups, and operational alerts via push notifications or configured WhatsApp notifications.',
          'Maintaining immutable clinical audit logs and preventing unauthorized access.',
        ],
      ),
      _LegalSectionData(
        heading: '4. Security & Privacy Controls',
        body: 'Witte Dental enforces layered protection across transport, device storage, and clinical interfaces:',
        bullets: [
          'HTTPS/TLS encryption for all API communication between client apps and servers.',
          'Hardware-backed local token storage using Android Keystore and iOS Keychain.',
          'Configurable biometric unlock, idle session auto-lock, and OS app-switcher privacy screen / screenshot restriction.',
          'Role-based access control (RBAC) and branch/tenant isolation headers on every request.',
        ],
      ),
      _LegalSectionData(
        heading: '5. App Permissions',
        body: 'Mobile device permissions are optional and requested only when invoking related features:',
        bullets: [
          'Camera / Photo Library / Files: uploading patient reports, clinical documents, or clinic logos.',
          'Biometrics: optional fast screen unlock.',
          'Notifications: appointment, billing, and clinic alert delivery.',
        ],
      ),
      _LegalSectionData(
        heading: '6. Third-Party Service Providers',
        body: 'We never sell, rent, or use patient or clinic data for third-party advertising. Trusted sub-processors include Firebase (push notifications & crash diagnostics), the clinic’s configured payment processor, and clinic-configured WhatsApp notification providers.',
      ),
      _LegalSectionData(
        heading: '7. Data Retention & User Rights',
        body: 'Account identifiers remain active while your clinic relationship or user account is open. You may request access, correction, or account deletion at any time via Profile & Security or the Account Deletion guide.',
      ),
      _LegalSectionData(
        heading: '8. Contact & Grievance Officer',
        body: 'Macincode Technologies • Privacy & Compliance Support: support@witte.macincode.com or info@macincode.com.',
      ),
    ],
  ),
  LegalDocumentType.terms: _LegalDocumentData(
    title: 'Terms of Service',
    badge: 'December 2026 • v2.4',
    updated: 'Effective Date: December 10, 2026 • Witte Dental PMS',
    summary: 'Governs access and authorized use of the Witte Dental PMS web dashboard and mobile applications by clinics, clinicians, staff, and patients.',
    externalUrl: app_cfg.AppConfig.termsOfServiceUrl,
    icon: Icons.description_outlined,
    sections: [
      _LegalSectionData(
        heading: '1. Acceptance & Eligible Users',
        body: 'By signing in to or using Witte Dental PMS, you agree to these Terms of Service. Access is limited to authorized clinic owners, branch administrators, licensed dental practitioners, clinic staff, and registered patients.',
      ),
      _LegalSectionData(
        heading: '2. Account Security & Role Isolation',
        body: 'Users are responsible for safeguarding their login passwords, device PINs, and biometric credentials:',
        bullets: [
          'Accounts are strictly personal; sharing credentials across staff or branches is prohibited.',
          'Administrators must promptly deactivate accounts of separated staff members.',
          'All mutations are recorded in tenant audit logs for accountability.',
        ],
      ),
      _LegalSectionData(
        heading: '3. Clinical & Medical Responsibility Disclaimer',
        body: 'Witte Dental PMS is a clinical documentation, scheduling, imaging viewer, and practice administration tool:',
        bullets: [
          'Software outputs, including optional AI-generated patient summaries, treatment templates, and automated reminders, are assistive only and do not constitute medical advice.',
          'Licensed dentists and healthcare providers remain solely responsible for clinical diagnoses, prescriptions, DICOM image interpretation, sterilization verification, and patient consent.',
        ],
      ),
      _LegalSectionData(
        heading: '4. Multi-Branch Data Ownership',
        body: 'Each subscribing dental organization retains full ownership of its clinic operational data, patient records, inventory logs, and financial records. Cross-branch UHID lookup requires explicit branch permission.',
      ),
      _LegalSectionData(
        heading: '5. Payments, Invoices & Subscriptions',
        body: 'Online patient fee collection uses the clinic’s configured payment processor and is subject to the clinic’s merchant configuration and applicable tax/GST rules. Clinic administrators are responsible for verifying settlement statuses, refunds, and statutory tax invoices.',
      ),
      _LegalSectionData(
        heading: '6. Acceptable Use & Prohibited Conduct',
        body: 'Users agree not to:',
        bullets: [
          'Attempt unauthorized cross-tenant access, API scraping, reverse engineering, or bypassing role checks.',
          'Upload unlawful content or misuse patient contact information outside clinical care.',
          'Tamper with sterilization logs, financial ledgers, or audit trails.',
        ],
      ),
      _LegalSectionData(
        heading: '7. Updates, Availability & Minimum Versions',
        body: 'To maintain clinical security and regulatory compliance, Witte Dental PMS may enforce mandatory app version updates and issue periodic maintenance releases.',
      ),
      _LegalSectionData(
        heading: '8. Termination & Legal Contact',
        body: 'You may discontinue use and delete your account at any time via Profile & Security -> Delete Account or by contacting support@witte.macincode.com.',
      ),
    ],
  ),
  LegalDocumentType.deleteAccount: _LegalDocumentData(
    title: 'Account & Data Deletion',
    badge: 'December 2026 • v2.4',
    updated: 'Effective Date: December 10, 2026 • Witte Dental PMS',
    summary: 'Step-by-step instructions for permanently deactivating your Witte Dental PMS account, revoking device tokens, and understanding clinical record retention.',
    externalUrl: app_cfg.AppConfig.accountDeletionUrl,
    icon: Icons.delete_sweep_outlined,
    sections: [
      _LegalSectionData(
        heading: 'Option 1: Immediate In-App Self-Service Deletion',
        body: 'You can delete your own login account directly inside the Witte Dental PMS app:',
        bullets: [
          'Sign in to the Witte Dental PMS mobile app.',
          'Open the navigation drawer or Settings and select Profile & Security.',
          'Tap Delete Account under Legal & Account Deletion.',
          'Enter your account password (and optional reason) and tap Delete Permanently.',
        ],
      ),
      _LegalSectionData(
        heading: 'Option 2: Email / Support-Assisted Deletion',
        body: 'If you cannot access the app, email support@witte.macincode.com or info@macincode.com from your registered email address or phone number:',
        bullets: [
          'Include your Full Name, Registered Email/Phone, Role (Patient/Doctor/Staff/Admin), Clinic/Branch Name, and UHID (if applicable).',
          'Our support team verifies ownership within 48 hours and completes deletion within 7 business days.',
        ],
      ),
      _LegalSectionData(
        heading: 'What Data Is Immediately Deleted',
        body: 'Upon confirmation, the following personal access data is permanently removed or invalidated:',
        bullets: [
          'Account login credentials and active authentication / refresh tokens.',
          'Registered Firebase Cloud Messaging (FCM) push notification device tokens.',
          'Personal sign-in contact identifiers (email, phone, profile identifiers) where permitted by law.',
          'Local secure storage credentials and offline cached session data on the device.',
        ],
      ),
      _LegalSectionData(
        heading: 'What Data May Be Retained for Legal Compliance',
        body: 'Under applicable healthcare record-keeping and financial regulations, clinics may retain statutory records in restricted or anonymized archive form:',
        bullets: [
          'Signed clinical treatment notes, dental prescriptions, diagnostic imaging, and encounter histories.',
          'Completed financial invoices, online payment receipts, and tax/GST accounting ledgers.',
          'System audit log entries required for clinical compliance verification.',
        ],
      ),
      _LegalSectionData(
        heading: 'Effect of Deletion',
        body: 'Account deletion is permanent for login access. Upcoming portal access is immediately revoked, and re-using the service requires creating a new registration through your dental clinic.',
      ),
    ],
  ),
};

class LegalDocumentScreen extends StatefulWidget {
  const LegalDocumentScreen({
    super.key,
    this.initialType = LegalDocumentType.privacy,
    this.onRequestAccountDeletion,
  });

  final LegalDocumentType initialType;
  final VoidCallback? onRequestAccountDeletion;

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  late LegalDocumentType _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
  }

  Future<void> _openInBrowser(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      Get.snackbar(
        'Unable to open link',
        rawUrl,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = _legalDocuments[_selectedType]!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return Scaffold(
      appBar: ThemeAwareAppBar(
        title: doc.title,
        showDrawerLogo: true,
        centerTitle: false,
        actions: [
          AppBarActionButton(
            icon: Icons.open_in_new_rounded,
            tooltip: 'Open in Browser',
            onPressed: () {
              HapticUtils.selection();
              _openInBrowser(doc.externalUrl);
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          SegmentedButton<LegalDocumentType>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              backgroundColor: cardColor,
              selectedBackgroundColor: pureDark
                  ? AppTheme.pureDarkContainerHigh
                  : scheme.primary.withValues(alpha: 0.14),
              selectedForegroundColor: scheme.primary,
              side: BorderSide(color: borderColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
            segments: const [
              ButtonSegment(
                value: LegalDocumentType.privacy,
                label: Text('Privacy', overflow: TextOverflow.ellipsis),
              ),
              ButtonSegment(
                value: LegalDocumentType.terms,
                label: Text('Terms', overflow: TextOverflow.ellipsis),
              ),
              ButtonSegment(
                value: LegalDocumentType.deleteAccount,
                label: Text('Deletion', overflow: TextOverflow.ellipsis),
              ),
            ],
            selected: {_selectedType},
            onSelectionChanged: (sel) {
              HapticUtils.selection();
              setState(() => _selectedType = sel.first);
            },
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: pureDark
                  ? AppTheme.pureDarkSurfaceColor
                  : (isDark
                        ? scheme.primaryContainer.withValues(alpha: 0.35)
                        : scheme.primaryContainer.withValues(alpha: 0.45)),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: pureDark
                    ? AppTheme.pureDarkBorderColor
                    : scheme.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(doc.icon, color: scheme.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            doc.updated,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: pureDark
                        ? AppTheme.pureDarkContainerHigh
                        : scheme.surface.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: pureDark
                          ? AppTheme.pureDarkBorderColor
                          : scheme.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    doc.badge,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  doc.summary,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ...doc.sections.map(
            (section) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 4,
                        height: 16,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          section.heading,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    section.body,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.48),
                  ),
                  if (section.bullets.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...section.bullets.map(
                      (bullet) => Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 7),
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: scheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                bullet,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  height: 1.42,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_selectedType == LegalDocumentType.deleteAccount &&
              widget.onRequestAccountDeletion != null) ...[
            const SizedBox(height: 6),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () {
                HapticUtils.medium();
                Navigator.of(context).pop();
                widget.onRequestAccountDeletion?.call();
              },
              icon: const Icon(Icons.delete_forever_rounded),
              label: const Text('Proceed to Delete My Account'),
            ),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              side: BorderSide(color: borderColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () {
              HapticUtils.selection();
              _openInBrowser(doc.externalUrl);
            },
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: const Text('Open Hosted Version in Browser'),
          ),
        ],
      ),
    );
  }
}
