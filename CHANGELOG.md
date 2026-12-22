# CHANGELOG

All notable changes to **Witte Dental PMS** (`witte_dental_pms`) are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

---

## [Unreleased] — 2026-12-22 — Self-Service Profile Editing, Cross-Role Profile Visibility, Interactive App Tour & Startup Hardening

### ✨ Added
- **Shared Profile Avatar, Image Resolver & Photo Picker** (`lib/features/shared/widgets/app_avatar.dart`):
  - Added `resolveBackendImageUrl`, `tryDecodeDataImage`, `showProfileImagePreview`, `AppAvatar` (supporting network images, base64 `data:image/` URIs, initials/icon fallbacks, and tap-to-preview lightbox), and `ProfilePhotoPicker` (Camera/Gallery image selection compressed to `800x800` base64 data URIs plus removal).
- **Self-Service Profile Edit Modal for Clinical & Admin Roles** (`lib/features/settings/widgets/profile_edit_sheet.dart`):
  - Added `ProfileEditSheet.show` for **Super Admin (1)**, **Admin (2)**, **Doctor (3)**, and **Staff (4)** with `ProfilePhotoPicker`, pinned header with back button (`Icons.arrow_back_rounded`), auto-calculated age from DOB, and role-aware submission to `/admin_profile`, `/doctor_profile`, `/update_staff`, and `/staff_profile`.
- **Interactive Role-Based Spotlight App Tour** (`lib/features/tour/models/app_tour_step.dart`, `lib/features/tour/widgets/app_tour_overlay.dart`, `lib/features/tour/services/app_tour_service.dart`, `lib/features/tour/data/role_tour_definitions.dart`):
  - Built `AppTourOverlay` with animated spotlight cutouts (`_SpotlightPainter`), directional tooltip pointer beak (`_TooltipBeakPainter`), consistent Step-1 accent color theming, pinned header/footer navigation (`Skip`, `Back`, `Next`/`Finish`), and exact `rectTransform` tab-slot spotlighting across `Light`, `Dark`, and `Pure Dark` themes.
  - Built `RoleTourDefinitions` walking users through the live opened **App Drawer** (menu button, identity & branch/family switcher deck, role-scoped modules) and every visible **Navbar Tab** across all five roles (`Super Admin`, `Admin/Owner`, `Doctor`, `Staff`, `Patient`).
  - Added Hive persistence (`app_tour_completed_*` preserved across `HiveService.clearAllData()`) via `AppTourService` plus on-demand replay triggers in the Drawer footer (`App Tour`) and `ProfileSecurityScreen` (`Interactive App Tour` -> `Start`).

### 🔄 Changed
- **Profile State Sync & Auth Persistence** (`lib/core/constants/api_endpoints.dart`, `lib/core/storage/hive_service.dart`, `lib/features/auth/data/models/user_model.dart`, `lib/features/auth/data/models/admin_login_response.dart`, `lib/features/auth/domain/repositories/auth_repository.dart`, `lib/features/auth/presentation/controllers/auth_controller.dart`):
  - Added `ApiEndpoints.currentUser` (`'/user'`), Hive JSON profile storage (`saveUserProfile` / `getUserProfile`) preserving binary `UserAdapter` compatibility, `copyWith` model helpers, reactive `userProfile` / `activeProfileImage`, `fetchCurrentUserProfile()`, and `updateCurrentUserProfile()`.
- **Profile & Security & Edit Profile UX** (`lib/features/settings/profile_security_screen.dart`, `lib/features/patients/patient_profile_edit_sheet.dart`):
  - Updated `ProfileSecurityScreen` to show `AppAvatar(..., enablePreview: true)`, fetch full `/user` profile details, add a `Profile Details` card for Roles 1–4, remove duplicate `Edit` buttons inside `Profile Details` (commented out) and `Profile & Emergency Info`, and retain the top account summary `Edit` button.
  - Upgraded `PatientProfileEditSheet` with `ProfilePhotoPicker` and added a pinned header with a leading back button (`Icons.arrow_back_rounded`) to both `PatientProfileEditSheet` and `ProfileEditSheet`.
- **Cross-Role Profile Photo Visibility & Form Pickers** (`lib/features/shared/widgets/hospital_ui.dart`, `lib/features/shared/widgets/role_based_drawer.dart`, `lib/features/admin/presentation/pages/admin_home_screen.dart`, `admin_patient_detail_screen.dart`, `patient_screen.dart`, `patient_list_management.dart`, `doctor_screen.dart`, `doctor_list_management.dart`, `staff_screen.dart`, `staff_list_management.dart`, `appointment_list_management.dart`, `lib/features/doctors/doctor_dashboard.dart`, `doctor_appointments_screen.dart`, `lib/features/staff/presentation/pages/staff_dashboard_screen.dart`, `staff_list_screen.dart`, `lib/features/patients/patient_dashboard.dart`, `patient_my_details_screen.dart`, `patient_portal_screens.dart`, `patient_book_appointment_screen.dart`, `patient_list_screen.dart`, `patient_details_screen.dart`):
  - Added `imageUrl` preview support to `HospitalDetailSheet.show`, replaced initial-only avatars with `AppAvatar` across dashboards, drawer, patient/doctor/staff directories, family profiles, appointment cards, and Patient doctor booking dropdowns, and integrated `ProfilePhotoPicker` into Admin Add/Edit sheets for Patients, Doctors, and Staff.
- **Role Dashboard Tour Integration** (`super_admin_dashboard_screen.dart`, `admin_home_screen.dart`, `doctor_dashboard.dart`, `staff_dashboard_screen.dart`, `patient_dashboard.dart`, `role_based_drawer.dart`):
  - Wired `GlobalKey` anchors (`tourHeaderKey`, `tourMenuKey`, navbar keys) and programmatic open/close drawer hooks (`_scaffoldKey`) across all five role dashboards.
- **Non-Blocking Cold Startup Initialization** (`lib/main.dart`, `lib/core/services/app_config.dart`, `lib/core/services/firebase_service.dart`):
  - Bounded `PackageInfo` / `DeviceInfoPlugin` calls with timeouts (`2s`), deferred `FirebaseService.initialize()` and `versionCheckService.checkForUpdate()` to run in background (`unawaited`) so `SplashPage` renders immediately, added `FirebaseService.analyticsOrNull` guard in `WitteDentalApp.navigatorObservers`, and set bounded timeouts on Firebase Messaging / Remote Config fetches.

### 🧪 Verification & Widget Tests
- **Widget Tests** (`test/ui/profile_security_ui_test.dart`, `test/ui/app_tour_ui_test.dart`):
  - Added UI coverage for `AppAvatar` URL resolution & base64 decoding, opening and dismissing `ProfileEditSheet` / `PatientProfileEditSheet` via back button, `RoleTourDefinitions` for all 5 roles, `RoleBasedDrawer` `App Tour` footer action, and `AppTourOverlay` spotlighting live drawer/navbar tabs with Step-1 color consistency and bottom-bar proximity across `Light`, `Dark`, and `Pure Dark` themes.
- **Verified Checks**:
  - `flutter analyze`: **0 issues found**.
  - `flutter test test/ui`: **88 / 88 tests passed**.

---

## [1.0.1+2] — 2026-12-18 — Navigation Refactor, Patient & Admin Role UI/UX Overhaul, and Visit Card Unification (`f8fc4a0`)

### 🎨 Role-Wide UI/UX Standardization, Visit Timeline & Card Redesign — by @Karthick

**Commit**: [`f8fc4a0`] UI/UX, theme consistency, navigation chrome, and widget test suite updates only; no backend, API contract, data model, controller business-logic, permission, or database changes.

#### 🧭 Navigation & Shared App Bar Chrome
- **Context-Aware Drawer vs. Back Navigation** (`lib/features/shared/widgets/role_based_drawer.dart`):
  - Added `AppLogoDrawerButton.isNavbarRouteForCurrentUser`, `AppLogoDrawerButton.shouldShowBackButton`, `AppLogoDrawerButton.auto(context)`, `AppBarBackButton`, and `RoleBasedDrawer.forScreen(context)` across pushed/non-navbar routes while attaching the Witte Dental app logo beside the drawer affordance on navbar/root destinations.
- **Shared Timeline Rail & Step Node** (`lib/features/shared/widgets/animated_timeline_widgets.dart`):
  - Narrowed the `AnimatedTimelineStep` gutter (`36px` rail + `8px` spacing) to give timeline cards more horizontal room on `360dp` viewports and aligned the node ring border to `Theme.of(context).scaffoldBackgroundColor` for `Pure Dark` OLED contrast.
- **Dedicated Activity Timeline & Medical Reports** (`lib/features/shared/screens/dedicated_timeline_screen.dart`, `lib/features/shared/widgets/medical_reports_section.dart`):
  - Applied `AppLogoDrawerButton.auto(context)`, `AppBarActionButton` actions, and `Pure Dark` (`#000000` / `AppTheme.pureDarkSurfaceColor` / `AppTheme.pureDarkBorderColor`) surface and hairline border tokens.

#### 🩺 Patient Role Flow, Visit Timeline & Unified Portal Cards
- **Patient Dashboard Hero, Next Appointment & Embedded Visit Timeline** (`lib/features/patients/patient_dashboard.dart`, `lib/features/patients/patient_visit_timeline_screen.dart`):
  - Upgraded `_buildNextAppointmentCard` with a primary-tinted header band (`NEXT APPOINTMENT` + `HospitalStatusBadge`), multi-line diagnosis title, and bordered metadata strip displaying date/time, doctor, tooth/area, and branch.
  - Upgraded the embedded `PatientVisitTimelineContent` header with completed/upcoming counts, bordered sort toggle (`Newest`/`Oldest`), `Full` screen trigger, `Pure Dark`-aware filter chips (`showCheckmark: false`), loading/empty/error cards, and redesigned `_TimelineVisitCard` using `scheme.primary` accents, `HospitalFormattedSummary` for doctor notes, and adaptive dark-mode medication tags.
  - Upgraded the standalone `PatientVisitTimelineScreen` (`_buildJourneyHeader` gradient & stat pills) and replaced plain concatenated sheet notes in `_showVisitDetailSheet` with a structured modal bottom sheet showing two-column clinical fields, stage-grouped formatted notes, individual medication cards, and pinned follow-up/prescriptions/payments actions.
- **Unified Lean Cards Across Visits, Prescriptions & Payments** (`lib/features/patients/patient_portal_screens.dart`, `lib/features/patients/patient_payments_content.dart`):
  - Aligned `PatientAppointmentsScreen`, `PatientPrescriptionsScreen`, and `PatientPaymentsContent` (`BILL`, `RECEIPT`, `RX BILL`) onto one consistent card pattern: neutral `cardColor` + `borderColor`, `scheme.primary`-tinted header band (`APT-ID`/`RX`/`BILL`/`RECEIPT`/`RX BILL`, date, `HospitalStatusBadge`), bold title + chevron affordance, and a single concise summary line on the closed card, keeping detailed breakdowns (tooth, treatment method, dosage schedule, payment mode, GST CGST/SGST splits, and references) inside the tap-to-open `HospitalDetailSheet.show` modal.
  - Applied `Pure Dark`-aware `FilterChip` styling on both `PatientAppointmentsScreen` and `PatientPrescriptionsScreen`.
- **Patient Clinical Record, Profile & Portal Sub-Screens** (`lib/features/patients/patient_my_details_screen.dart`, `lib/features/patients/patient_profile_edit_sheet.dart`, `lib/features/patients/patient_book_appointment_screen.dart`, `lib/features/patients/presentation/widgets/patient_consents_notes_tab.dart`, `lib/features/patients/presentation/widgets/patient_estimates_insurance_tab.dart`, `lib/features/patients/presentation/widgets/patient_safety_alerts_banner.dart`, `lib/features/treatments/presentation/widgets/patient_diagnosis_treatment_tab.dart`, `lib/features/treatments/presentation/widgets/treatment_booking_sheet.dart`):
  - Refined `Demographics & Emergency Contact` layout and `Pure Dark` / `Dark` / `Light` surface/border parity across booking steps, safety banners, consents/notes, estimates/insurance, and treatment booking sheets; updated empty state navigation in `patient_diagnosis_treatment_tab.dart`.
- **Profile & Security, Legal, Imaging & Phase-2 Patient Modules** (`lib/features/settings/profile_security_screen.dart`, `lib/features/settings/legal_document_screen.dart`, `lib/features/dicom/presentation/widgets/dicom_viewer_sheet.dart`, `lib/features/phase2/presentation/widgets/lab_case_attachments_sheet.dart`, `lib/features/clinical_ops/presentation/pages/clinical_ops_screen.dart`, `lib/features/phase2/presentation/pages/loyalty_membership_screen.dart`, `lib/features/phase2/presentation/pages/tele_dentistry_screen.dart`, `lib/features/phase2/presentation/pages/waitlist_screen.dart`, `lib/features/phase2/presentation/pages/witte_copilot_screen.dart`):
  - Modernized the Profile & Security UI and emergency contact/profile sections; updated `DicomViewerSheet` app bar actions and loading state; standardized cards, chips, bottom sheets, and `Pure Dark` OLED contrast across all remaining patient-accessible modules.

#### 🏥 Admin Role Flow & Clinical Management Screens
- **Admin Settings, Branches, Profile & Icons** (`lib/features/admin/presentation/pages/admin_settings_screen.dart`, `lib/features/admin/presentation/pages/hospital_branches_screen.dart`, `lib/features/settings/business_profile_screen.dart`, `lib/features/settings/app_icon_settings_page.dart`):
  - Applied `Pure Dark` AppBar surfaces, hairline dividers, `AppLogoDrawerButton.auto` / `AppBarActionButton` controls, and bordered selection/settings card groups.
- **Directory, Staff, Inquiries, Inventory & Pharmacy Modules** (`doctor_screen.dart`, `doctor_list_management.dart`, `doctor_credentials_sheet.dart`, `staff_screen.dart`, `staff_list_management.dart`, `staff_details_screen.dart`, `inquiries_screen.dart`, `inquiry_list_management.dart`, `inventory_screen.dart`, `inventory_list_management.dart`, `pharmacy_screen.dart`, `pharmacy_list_management.dart`):
  - Unified preview cards, `ChoiceChip` filters, bordered list cards, and `Pure Dark` modal sheets across all Admin directory and catalog management screens.
- **Admin Patient Details, Enterprise Phase-2, Clinical Ops & Payroll** (`admin_patient_detail_screen.dart`, `clinic_payment_sheet.dart`, `hq_command_screen.dart`, `referrals_screen.dart`, `specialty_vitals_screen.dart`, `flying_roster_screen.dart`, `supply_chain_screen.dart`, `coding_fee_books_screen.dart`, `witte_scanner_screen.dart`, `chairside_queue_screen.dart`, `payslip_screen.dart`):
  - Upgraded multi-tab scorecards, filter chip bars (including horizontal `SingleChildScrollView` overflow fix on `supply_chain_screen.dart`), queue/roster/FEFO/coding cards, credential/vitals sheets, and payslip AppBar actions.

#### 🧪 Verification & Widget Tests
- **Expanded UI Test Coverage**:
  - Updated `test/ui/nav_and_appbar_ui_test.dart`, `test/ui/patient_dashboard_ui_test.dart`, and `test/ui/patient_screens_ui_test.dart`.
  - Added `test/ui/profile_security_ui_test.dart`, `test/ui/patient_remaining_screens_ui_test.dart`, `test/ui/patient_visit_timeline_ui_test.dart`, and `test/ui/admin_remaining_screens_ui_test.dart` covering `Light`, `Dark`, and `Pure Dark` themes.
- **Verified Checks**:
  - `flutter analyze`: **0 issues found** across modified Patient, Admin, Shared UI, and test files.
  - `flutter test test/ui`: **52 / 52 tests passed**.

---

## [1.0.1+2] — 2026-12-18 — Portal Card Unification, Clinical Record Overhaul & Membership/Loyalty Split (`f8f1832`)

### 🎨 Patient Portal, Clinical Record, Tele-Dentistry & Membership/Loyalty Refinement — by @Karthick

**Commit**: [`f8f1832`](https://github.com/macincode/witte-dental/commit/f8f1832860304f50627c3cf9a622b6d153b8ad0a). UI/UX, drawer route split, and widget test updates on top of [`f8fc4a0`](https://github.com/macincode/witte-dental/commit/f8fc4a0e03be6a491251312f6d2e4de20736e40f); no backend, API contract, data model, controller business-logic, permission, or database changes.

#### ✨ Added
- **Standalone Memberships Screen** (`lib/features/phase2/presentation/pages/memberships_screen.dart`):
  - Created `MembershipsScreen` and wired `AppConstants.membershipsRoute` in `lib/app/routes/app_pages.dart` so Memberships opens as its own drawer destination separate from Loyalty & Refills.

#### 🔄 Changed
- **Patient Visit Timeline Procedure Wrapping** (`lib/features/patients/patient_visit_timeline_screen.dart`):
  - Replaced the single-line `Row` ellipsis truncation on `_TimelineVisitCard`'s `Procedure / Treatment:` row with inline `Text.rich` (`TextSpan`) so longer procedure descriptions wrap cleanly.
- **Unified Calendar Date-Badge Portal Cards across Visits, Prescriptions & Payments** (`lib/features/patients/patient_portal_screens.dart`, `lib/features/patients/patient_payments_content.dart`):
  - Redesigned `PatientAppointmentsScreen` (`Visits`), `PatientPrescriptionsScreen` (`My Prescriptions`), and `PatientPaymentsContent` (`My Payments`) into scrollable filterable layouts with interactive neutral stat tiles (`_VisitStatPill`, `_SummaryMetricTile`), inline `HospitalSearchField`, `Pure Dark`-aware `FilterChip` bars, section headers, and single-container `50x54` calendar date-badge cards (`dd`/`MMM`, `HospitalStatusBadge`, concise single-line subtitle, and chevron affordance) that open `HospitalDetailSheet.show` on tap.
- **Clinical Record Overhaul & Embedded Sub-Module Unification** (`lib/features/patients/patient_my_details_screen.dart`, `lib/features/patients/presentation/widgets/patient_safety_alerts_banner.dart`, `lib/features/patients/presentation/widgets/patient_consents_notes_tab.dart`, `lib/features/patients/presentation/widgets/patient_estimates_insurance_tab.dart`, `lib/features/shared/widgets/medical_reports_section.dart`, `lib/features/treatments/presentation/widgets/patient_diagnosis_treatment_tab.dart`, `lib/features/treatments/presentation/widgets/tooth_chart_widget.dart`):
  - Removed the top patient details hero card (`_HeroPill`) from `PatientMyDetailsScreen`, moved Mobile/Email/Age-Gender details into `Demographics & Emergency Contact`, and added 4 Overview shortcut tiles (`Visits`, `Plans`, `Reports`, `Rx`).
  - Unified Visits, Prescriptions, DICOM & Labs, Tooth & Plans, Medical Reports, Consents & Notes, and Estimates/Insurance/EMI panels onto neutral bordered single-container cards with detail sheets and `Pure Dark` surface/border parity.
- **Tele-Dentistry Screen Redesign** (`lib/features/phase2/presentation/pages/tele_dentistry_screen.dart`):
  - Redesigned `TeleDentistryScreen` with count tabs, `FilterChip` bars (`All`/`Scheduled`/`Completed` and `All`/`Pending`/`Completed`/`Red Flag`), unified `_TeleRecordCard` (`50x54` calendar date badges + `HospitalDetailSheet.show`), and `Pure Dark`-styled triage and check-in modal sheets.
- **Loyalty & Refills Screen Focus & Deep-Link Routing** (`lib/features/phase2/presentation/pages/loyalty_membership_screen.dart`, `lib/app/routes/app_pages.dart`, `lib/features/admin/presentation/pages/pharmacy_screen.dart`, `lib/features/patients/patient_my_details_screen.dart`):
  - Focused `LoyaltyMembershipScreen` (`AppConstants.loyaltyWalletRoute`) on 3 dedicated tabs (`Loyalty Wallet`, `Refills` with status filters, and `Receipt Vault`).
  - Updated `PharmacyScreen` (`initialTab: 1`) and `PatientMyDetailsScreen` (`arguments: const {'tabIndex': 1}`) to deep-link directly to the Refills tab.
- **Widget Tests** (`test/ui/patient_screens_ui_test.dart`, `test/ui/patient_remaining_screens_ui_test.dart`):
  - Updated assertions for the calendar date-badge cards and removed Clinical Record hero banner, and added widget coverage for `TeleDentistryScreen`, `MembershipsScreen`, and the 3-tab `LoyaltyMembershipScreen` across `Light`, `Dark`, and `Pure Dark` themes.

#### 🧪 Verified
- `flutter analyze`: **0 issues found**.
- `flutter test test/ui`: **54 / 54 tests passed**.

---

## [1.0.1+2] — 2026-12-18 — Skool Deck Drawer, Notifications Inbox, Patient Navigation & AppBar Cleanup (`63f7156`)

### 🎨 Navigation Drawer Redesign, Role Notification Chrome & Patient Dashboard Refinement — by @Karthick

**Commit**: [`63f7156`](https://github.com/macincode/witte-dental/commit/63f71569628323999813b70623d845c1a2eaa0b6) (merged via [`95b401c`](https://github.com/macincode/witte-dental/commit/95b401c4c948874168ebbfa40a71eabd97108444)). UI/UX, navigation structure, notification inbox, AppBar chrome, and widget test updates on top of [`f8f1832`](https://github.com/macincode/witte-dental/commit/f8f1832860304f50627c3cf9a622b6d153b8ad0a); no backend, API contract, data model, controller business-logic, or database changes.

#### ✨ Added
- **Shared Notifications Inbox Screen & Action Button** (`lib/features/notifications/presentation/pages/notifications_screen.dart`, `lib/features/shared/widgets/theme_aware_app_bar.dart`, `lib/core/constants/app_constants.dart`, `lib/app/routes/app_pages.dart`):
  - Added `NotificationsScreen` wired to `AppConstants.notificationsRoute` (`/notifications`) with role- and family-member-aware notification loading (`ApiEndpoints.getNotifications`), `All`/`Unread` `FilterChip` filters, tap-to-mark-read (`ApiEndpoints.changeNotificationStatus`), `HospitalDetailSheet.show` previews, pull-to-refresh, and `Light`/`Dark`/`Pure Dark` styling.
  - Added `AppBarNotificationButton` in `theme_aware_app_bar.dart` routing Super Admin users to `AppConstants.superAdminNotifications` and all other roles to `AppConstants.notificationsRoute`.

#### 🔄 Changed
- **Skool Deck-Style Role Navigation Drawer** (`lib/features/shared/widgets/role_based_drawer.dart`):
  - Redesigned `RoleBasedDrawer` with a Skool Deck-inspired tall curved header backdrop (`Positioned.fill` + `_SkoolDeckCurveClipper` cubic-Bézier wave, subtle `4x4` matrix dots, and `EdgeInsets.fromLTRB(16, 14, 16, 42)` padding), floating identity workspace deck card with inline Family Member and Branch switchers, clean section dividers without item counts, layered navigation tiles (`_buildDeckTile`) with active primary borders, and no drawer filter bar.
  - Tailored the Patient drawer view: removed `Settings` from the footer (retaining `Logout` only), while moving `My Payments` into the drawer and removing `AI Care Assistant` and `Profile & Security` (`lib/core/navigation/role_based_navigation.dart`).
- **Patient Bottom Navigation, Dashboard Shortcuts & Circular Ask AI FAB** (`lib/features/patients/patient_dashboard.dart`, `lib/features/settings/profile_security_screen.dart`, `lib/features/phase2/presentation/widgets/witte_copilot_scanner_widgets.dart`):
  - Replaced the Patient bottom navigation `Payments` tab with `Profile` rendering `ProfileSecurityScreen(embedded: true)`, and mapped `AppConstants.patientPaymentsRoute` under the `'accounts'` permission slug in `RoleBasedNavigation.getModuleForRoute`.
  - Replaced the Patient hero card's `Clinical Record` / `My Visits` buttons with a full-width `Book Appointment` (or `Clinic Enquiry`) action, updated `Care Shortcuts` (`Tooth & Plans`, `Tele-Care`, `Lab Cases`, `Loyalty & Refills`), removed the floating `Book Appointment` FAB, and updated `FloatingCopilotFab` with `circular: true` (`CircleBorder` icon-only `Ask AI` button).
- **Root Navbar Notification Action & Pushed Screen AppBar Cleanup** (`lib/features/admin/presentation/pages/admin_home_screen.dart`, `lib/features/doctors/doctor_dashboard.dart`, `lib/features/doctors/doctor_appointments_screen.dart`, `lib/features/doctors/doctor_earnings_screen.dart`, `lib/features/staff/presentation/pages/staff_dashboard_screen.dart`, `lib/features/patients/patient_portal_screens.dart`, `lib/features/patients/patient_my_details_screen.dart`, `lib/features/admin/presentation/pages/admin_settings_screen.dart`, `lib/features/settings/profile_security_screen.dart`, and pushed clinical/admin screens):
  - Replaced root navbar AppBar `Refresh` buttons with `AppBarNotificationButton()` (including embedded Patient/Doctor tabs, `AdminHomeScreen`, `AdminSettingsScreen`, `DoctorDashboard`, and `StaffDashboardScreen`), removed AppBar `Refresh` buttons on pushed back-navigation screens, and preserved the original `Refresh` action handlers commented inline for future reuse.
  - Replaced redundant `AdminHomeScreen` quick actions (`Visits`, `Patients`, `Accounts`, `Settings`) with direct `Queue`, `Inquiries`, `Pharmacy`, and `Inventory` shortcuts.
- **Widget Tests** (`test/ui/nav_and_appbar_ui_test.dart`, `test/ui/patient_dashboard_ui_test.dart`, `test/ui/admin_home_ui_test.dart`, `test/ui/admin_remaining_screens_ui_test.dart`, `test/ui/patient_remaining_screens_ui_test.dart`, `test/ui/profile_security_ui_test.dart`):
  - Added tests for the Skool Deck drawer (`Admin` across `Light`/`Dark`/`Pure Dark` themes and `Patient` drawer exclusions/items), `AppBarNotificationButton` navigation to `NotificationsScreen`, circular `Ask AI` FAB, `Profile` bottom nav tab, updated Patient/Admin shortcuts, and AppBar notification vs. no-refresh assertions across root and pushed routes.

#### 🧪 Verified
- `flutter analyze`: **0 issues found**.
- `flutter test test/ui`: **56 / 56 tests passed**.

---

## [1.0.1+2] — 2026-12-18 — Doctor Role Overhaul, Patient Profile & Add Sheet, Clinic Messages, Circular Ask AI FAB & Compile Fixes (`0ee7278`)

### 🎨 Doctor Workflow, Patient Management, Messaging & Floating Chrome Standardization — by @Karthick

**Commit**: [`0ee7278`](https://github.com/macincode/witte-dental/commit/0ee72789976c6515975e2b6ad62013fdbefb6cb9). UI/UX enhancements, drawer footer refinement, circular Ask AI FAB unification, merge compile fixes, and widget test updates on top of [`95b401c`](https://github.com/macincode/witte-dental/commit/95b401c4c948874168ebbfa40a71eabd97108444); no backend, API contract, data model, controller business-logic, or database changes.

#### 🔄 Changed
- **Doctor Flow Overhaul** (`lib/features/doctors/doctor_dashboard.dart`, `lib/features/doctors/doctor_appointments_screen.dart`, `lib/features/doctors/doctor_earnings_screen.dart`):
  - Upgraded `DoctorDashboard` AppBar (`AppBarNotificationButton`, active clinic branch dot subtitle, `Pure Dark` divider), `CLINICAL PRACTICE` hero card (`Today's Schedule` & `Chair Queue` actions), 2x2 clinical KPI grid (`Today's Visits`, `Total Patients`, `Pending / Chair`, `Completed Today`), `Next Consultation` spotlight card with `Chart & Plan` & `Manage Visit`, and horizontal `Clinical Shortcuts` deck.
  - Redesigned `DoctorAppointmentsScreen` with Previous/Next/Today date stepper, 4-stat daily summary bar (`Total`, `Waiting`, `In Chair`, `Done`), `HospitalSearchField`, `FilterChip` bar (`All`, `Scheduled`, `In Progress`, `Completed`), `58x54` time-slot cards, quick status menu, and enriched `HospitalDetailSheet` modals.
  - Redesigned `DoctorEarningsScreen` with `Pure Dark` AppBar, gradient `TOTAL DOCTOR EARNINGS` hero card (`View & Download Payslip`), `Cases Settled` / `Avg Share` stats, ledger search, and `50x54` calendar date-badge payout cards.
- **Doctor Drawer Footer** (`lib/features/shared/widgets/role_based_drawer.dart`):
  - Updated `RoleBasedDrawer` footer (`!isPatientView && !isDoctorView`) to hide the footer **Settings** button for Doctors as well as Patients, keeping **Sign Out** only while retaining `Profile & Password` in the Doctor drawer list.
- **Patient Directory, Add/Edit Sheet & Patient Profile** (`lib/features/admin/presentation/pages/patient_screen.dart`, `lib/features/admin/presentation/pages/patient_list_management.dart`, `lib/features/admin/presentation/pages/admin_patient_detail_screen.dart`):
  - Polished `PatientScreen` AppBar subtitle (`Directory & Registration`), conditional notification button, and header action buttons.
  - Redesigned `AddPatientHelper.addPatientSheet` with a pinned header/footer modal, `Pure Dark` styling, 3 grouped form sections (`Patient Identity`, `Contact & Demographics`, `Emergency Contact`), normalized `Male`/`Female`/`Others` dropdown values, auto-calculated age from DOB, and proper controller disposal; upgraded the Patient List filter picker to a `Pure Dark` bottom sheet and styled the AI summary dialog.
  - Enhanced `AdminPatientDetailScreen` with patient UHID subtitle, `Pure Dark` hero gradient parity, 4 interactive Overview metric tiles (`Visits`, `Rx`, `Lab Cases`, `DICOM`), warning/error pills for `Medical History` conditions & allergies, `50x54` date/Rx badge cards with `HospitalDetailSheet.show` on `Visits` & `Prescriptions`, and full-width `3D Scans & Attachments` buttons on `Lab Cases`.
- **Clinic Messages & Circular Ask AI Floating Button** (`lib/features/patients/clinic_messages_screen.dart`, `lib/features/phase2/presentation/widgets/witte_copilot_scanner_widgets.dart`, `lib/features/admin/presentation/pages/admin_home_screen.dart`, `lib/features/staff/presentation/pages/staff_dashboard_screen.dart`, `lib/features/phase2/presentation/pages/witte_scanner_screen.dart`):
  - Enhanced `ClinicMessagesScreen` with `RoleBasedDrawer.forScreen`, encrypted subtitle & channel selector, `FilterChip` thread switcher, `Pure Dark` message bubbles & composer bar, and `HospitalEmptyState`.
  - Standardized `FloatingCopilotFab` across `AdminHomeScreen`, `DoctorDashboard`, `StaffDashboardScreen`, and `WitteScannerScreen` to the circular icon-only `Ask AI` FAB (`circular: true`), cleared duplicate hardcoded `heroTag` strings, increased `dockAware` bottom clearance (`104px`), and added `Pure Dark` styling to `WitteScannerBottomDockBar`.

#### 🐛 Fixed
- **Post-Merge Compilation & Overflow Fixes** (`lib/features/clinical_ops/presentation/pages/chairside_queue_screen.dart`, `lib/features/patients/patient_book_appointment_screen.dart`):
  - Removed stray closing brackets/parens in `ChairsideQueueScreen` left after extracting `_buildQueueCard`, added `isExpanded: true` on the Chair / Operatory dropdown to prevent `RenderFlex` overflow, and fixed a closing `],` mismatch in `PatientBookAppointmentScreen`.

#### 🧪 Verified & Widget Tests
- **Tests Added / Updated** (`test/ui/doctor_screens_ui_test.dart`, `test/ui/admin_appointments_patients_ui_test.dart`, `test/ui/admin_home_ui_test.dart`, `test/ui/nav_and_appbar_ui_test.dart`):
  - Added widget tests covering `DoctorDashboard`, `DoctorAppointmentsScreen`, `DoctorEarningsScreen`, `AddPatientHelper.addPatientSheet`, `AdminPatientDetailScreen`, `ClinicMessagesScreen`, circular `Ask AI` FAB across Admin/Doctor dashboards, and Doctor drawer footer omission of `Settings`.
- **Verified Checks**:
  - `flutter analyze` on all modified Doctor, Patient, Messaging, FAB, and test files: **0 issues found**.
  - `flutter test test/ui`: **62 / 62 tests passed**.

---

## [1.0.1+2] — 2026-12-21 — Doctor Lab Cases, Operational Modules, Chairside Queue, Witte Scanner & Clinical Timeline Overhaul (`cf46fb1`)

### 🎨 Clinical Operations, Doctor Modules, Scanner Controls & Timeline Unification — by @Karthick

**Commit**: [`cf46fb1`](https://github.com/macincode/witte-dental/commit/cf46fb1cc291b47ffa9cc6f2d65b070e1a70e45f). Comprehensive UI/UX enhancements across Lab Cases, Doctor operational/phase-2 modules, Chairside Queue, Witte Scanner & bottom dock bar, and Clinical/Consultation Timelines on top of [`0ee7278`](https://github.com/macincode/witte-dental/commit/0ee72789976c6515975e2b6ad62013fdbefb6cb9); no backend, API contract, data model, controller business-logic, permission, or database changes.

#### 🔬 Lab Cases & Attachment Sheets
- **Lab Cases Cards, New Case Form & Prep/Shade/AWB Modal** (`lib/features/clinical_ops/presentation/pages/clinical_ops_screen.dart`, `lib/features/phase2/presentation/widgets/lab_case_attachments_sheet.dart`):
  - Added right-chevron affordances (`Icons.chevron_right_rounded`) on Lab Cases cards to highlight tap-to-inspect details.
  - Redesigned the Add/Edit Lab Case bottom sheet (`CASE & PATIENT`, `PROSTHESIS & SHADE`, `LAB, DATES & WORKFLOW` sections) and Prep/Shade & Courier AWB modal (`CROWN PREP & PONTIC DESIGN`, `3-ZONE SHADE MAP (VITA)`, `COURIER & AWB TRACKING`) with `Pure Dark` surface/border parity and close actions.
  - Upgraded `LabCaseAttachmentsSheet` (`3D Scans & Lab Timeline`) with `Pure Dark` styling, close button, tabbed `Scans & Files` / `Portal Updates` navigation, and structured attachment preview cards.

#### 🩺 Doctor Operational & Phase-2 Modules
- **Inter-Branch Referrals & Inquiry Triage** (`lib/features/phase2/presentation/pages/referrals_screen.dart`, `lib/features/admin/presentation/pages/inquiries_screen.dart`, `lib/features/admin/presentation/pages/inquiry_list_management.dart`):
  - Upgraded `ReferralsScreen` with `RoleBasedDrawer.forScreen(context)`, AppBar subtitle (`Cross-branch specialist handoffs`), 4-stat summary strip (`Total`, `In Flow`, `Urgent`, `Returned`), `HospitalSearchField`, direction & stage filter chips, chevron detail preview cards, `_StatusNotesDialog`, and `Pure Dark`-aware `_CreateReferralSheet` (with `isExpanded: true` on the Urgency dropdown to prevent horizontal overflow).
  - Upgraded `InquiryScreen` with `RoleBasedDrawer.forScreen(context)`, Doctor triage subtitle (`Doctor Triage & Follow-Up`), high-contrast `Open Full Inquiry Queue` CTA, bordered empty state, and `Recent Inquiries` chevron cards.
  - Upgraded `InquirylistManagement` with role-aware triage subtitle, Date Range `AppBarActionButton` opening a `Pure Dark` modal bottom sheet (`Filter by Date Range`), 3-stat strip (`Total`, `Pending`, `Reviewed`), `HospitalSearchField`, and `ChoiceChip` status filters.
- **Tele-Dentistry, Waitlist, Flying Roster & Specialty Vitals** (`lib/features/phase2/presentation/pages/tele_dentistry_screen.dart`, `lib/features/phase2/presentation/pages/waitlist_screen.dart`, `lib/features/phase2/presentation/pages/flying_roster_screen.dart`, `lib/features/phase2/presentation/pages/specialty_vitals_screen.dart`):
  - Added Doctor AppBar subtitle (`Video triage rooms & recall alerts`), KPI summary rows, `HospitalSearchField` on both tabs, and enhanced `_CreateTeleConsultSheet` & `_RespondJourneySheet` in `TeleDentistryScreen` while preserving all existing Patient assertions.
  - Redesigned `WaitlistScreen` with a 4-metric summary strip (`Total`, `Waiting`, `Notified`, `Priority`), search & priority/status filter chips (`All`, `Waiting`, `Notified`, `Urgent`, `VIP`), chevron + `HospitalDetailSheet.show` cards with inline `Notify Slot` / `Mark Booked`, and a `Pure Dark` `_AddWaitlistSheet` with priority chips and slot presets.
  - Redesigned `FlyingRosterScreen` with `RoleBasedDrawer.forScreen(context)`, AppBar subtitle, `RefreshIndicator` and KPI rows on both tabs, `HospitalSearchField`, `dd`/`MMM` calendar date-badge shift & attendance cards with detail sheets, GPS shift clock card, and a `Pure Dark` `_AssignShiftSheet`.
  - Upgraded `SpecialtyVitalsScreen` (preserving standalone & `embedded` modes) with `RoleBasedDrawer.forScreen(context)`, AppBar subtitle, `RefreshIndicator`, KPI strips, search + safety/specialty filter chips (`Alerts`, `ASA III–IV`, `Endo`, `Ortho`, `Implant`), vital metric pills (`BP`, `SpO2`, `LA`), highlighted safety alert banners, UDI flowsheet cards, and a `Pure Dark` `_LogVitalsSheet` with `ASA I–IV` chip selector.

#### ⚡ Chairside Queue, Witte Scanner & Clinical Timelines
- **Chairside Queue** (`lib/features/clinical_ops/presentation/pages/chairside_queue_screen.dart`):
  - Added `RoleBasedDrawer.forScreen(context)`, active date & queue count AppBar subtitle, 4-stat KPI strip (`Total`, `Waiting`, `In Chair`, `Billing/Done`), `HospitalSearchField`, live counts on stage `ChoiceChip` filters (`All (N)`, `Waiting (N)`, etc.), 6-step visual stage progress bars, color-coded stage badges, patient initial tiles, `HospitalDetailSheet.show` previews, and stage-safe `ReorderableListView` drag ordering.
- **Witte Scanner & Bottom Dock Bar** (`lib/features/phase2/presentation/pages/witte_scanner_screen.dart`, `lib/features/phase2/presentation/widgets/witte_copilot_scanner_widgets.dart`):
  - Updated `WitteScannerScreen` to `RoleBasedDrawer.forScreen(context)`, styled KPI cards (`Signals`, `Critical`, `At-Risk Value`), finding cards with scope icons, `AppTheme.warningColor` priority tags, chevrons, and `HospitalDetailSheet.show` inspection modals, `Clear` multi-select action, highlighted `_ScannerParamChip` parameter pills, one-tap `Reset` filter chip, query clear icon button, scrollable empty state, and `Pure Dark` surface/border parity on `WitteScannerBottomDockBar` (`_MiniSelect` & scan input).
- **Clinical Timeline & Doctor Home Consultation Timeline** (`lib/features/shared/widgets/clinical_activity_timeline.dart`, `lib/features/shared/screens/dedicated_timeline_screen.dart`):
  - Applied `Pure Dark` / `Dark` / `Light` theme tokens across `ClinicalActivityTimeline`, `DedicatedTimelineScreen`, and `ClinicalTimelineCard`, with role-aware `DedicatedTimelineScreen` AppBar subtitles, compact sort toggle & tonal `Full` button, and scrollable empty state with `Reset Filters`.
  - Removed redundant summary count strips above the filter chips (retaining live counts directly on the filter chips) and refined `ClinicalTimelineCard` to place `HospitalStatusBadge` directly beside the ID badge container while positioning the expand/collapse chevron at the trailing end of the date/time row.

#### 🧪 Verified & Widget Tests
- **Tests Added / Updated** (`test/ui/doctor_screens_ui_test.dart`, `test/ui/patient_remaining_screens_ui_test.dart`):
  - Expanded `test/ui/doctor_screens_ui_test.dart` with widget coverage in `Pure Dark` for Lab Cases (`New Lab Case`, `3D Scans & Lab Timeline`, `Prep/Shade & AWB`), `ReferralsScreen`, `InquiryScreen`, `InquirylistManagement`, `TeleDentistryScreen`, `WaitlistScreen`, `FlyingRosterScreen`, `SpecialtyVitalsScreen`, `ChairsideQueueScreen`, `WitteScannerScreen`, Doctor home `Consultation Timeline`, and `DedicatedTimelineScreen`.
  - Updated `test/ui/patient_remaining_screens_ui_test.dart` for Lab Cases card chevrons and `3D Scans & Lab Timeline` tab labels.
- **Verified Checks**:
  - `flutter analyze` across modified Doctor, Clinical Ops, Phase-2, Timeline, and test files: **0 issues found**.
  - `flutter test test/ui`: **69 / 69 tests passed**.

---

## [Unreleased] — 2026-12-21 — Staff Workspace, Super Admin, Admin Management, Coding/Profile & Branch Analytics Overhaul

### 🎨 Multi-Role UI/UX Polish, Form Sheet Unification & Branch Dashboard Enhancements — by @Karthick

**Commit**: *Pending (uncommitted)*. UI/UX, form modal standardization, Pure Dark OLED parity, layout/lifecycle fixes, and widget test updates on top of [`cf46fb1`](https://github.com/macincode/witte-dental/commit/cf46fb1cc291b47ffa9cc6f2d65b070e1a70e45f); no backend, API contract, data model, controller business-logic, permission, or database changes.

#### 🧱 Shared Form & Modal Primitives
- **Unified Sheet Scaffold & Form Styling** (`lib/features/shared/widgets/hospital_ui.dart`):
  - Added `HospitalFormSheetScaffold`, `HospitalFormSectionHeader`, and `hospitalFormDecoration` for consistent drag handles, sectioned modal headers, themed `Light` / `Dark` / `Pure Dark` fields, and pinned submit footers across Admin & Phase-2 creation/edit flows.

#### 👥 Staff Workspace & Payroll Modules
- **Staff Home, Details, Payslip & Supply Chain** (`lib/features/staff/presentation/pages/staff_dashboard_screen.dart`, `lib/features/staff/presentation/screens/staff_details_screen.dart`, `lib/features/payroll/payslip_screen.dart`, `lib/features/phase2/presentation/pages/supply_chain_screen.dart`):
  - Redesigned `StaffDashboardScreen` with `AppLogoDrawerButton.auto(context)`, `AppBarNotificationButton`, active branch subtitle, hero workspace card (`Staff Workspace`, role pill, `Chair Queue` & `Inquiries` actions), 2-column `Department Overview` metric cards, 6-item `Workspace Shortcuts` strip (`Shift Clock`, `Waitlist`, `Tele-Care`, `Witte Scanner`, `Supply FEFO`, `AI Co-Pilot`), and circular `Ask AI` FAB.
  - Polished `StaffDetailsScreen` (`Pure Dark` card parity and `_buildInfoRow`), `PayslipScreen` (`RoleBasedDrawer.forScreen(context)`, 2-line `Monthly salary & PDF statement` subtitle, bordered retry card, and month `ChoiceChip` bar), and `SupplyChainScreen` (`RoleBasedDrawer.forScreen(context)` and `Batch expiry alerts & branch transfers` subtitle).

#### 🛡️ Super Admin Screens
- **Super Admin Dashboard & Notifications** (`lib/features/superadmin/presentation/pages/super_admin_dashboard_screen.dart`, `lib/features/superadmin/presentation/pages/admin_notifications_screen.dart`):
  - Upgraded `SuperAdminDashboardScreen` across `Overview`, `Businesses`, and `Subscription Plans` tabs with `Pure Dark` surfaces/borders, platform KPI cards, `ChoiceChip` filters with `Reset Filters`, business/plan cards, and `HospitalDetailSheet.show` inspection modals.
  - Upgraded `AdminNotificationsScreen` with `ChoiceChip` read-state filters, bordered notification cards, styled retry view, and `HospitalDetailSheet.show` with `Mark as Read` action.

#### 🏥 Admin Directory, Catalog, Coding, Profile & Branch Flows
- **Doctors, Staff, Inventory & Pharmacy Management** (`lib/features/admin/presentation/pages/doctor_screen.dart`, `lib/features/admin/presentation/pages/doctor_list_management.dart`, `lib/features/admin/presentation/pages/staff_screen.dart`, `lib/features/admin/presentation/pages/staff_list_management.dart`, `lib/features/admin/presentation/pages/inventory_screen.dart`, `lib/features/admin/presentation/pages/inventory_list_management.dart`, `lib/features/admin/presentation/pages/pharmacy_screen.dart`, `lib/features/admin/presentation/pages/pharmacy_list_management.dart`):
  - Added trailing `Icons.chevron_right_rounded` affordances on hub & listing cards, commented out redundant AppBar list-opening actions, and moved Edit/Delete actions from Staff, Inventory, and Pharmacy list cards into `HospitalDetailSheet` `actions` modals.
  - Added styled `ChoiceChip` role/category filters and migrated Add/Edit Doctor, Staff, Inventory, and Medicine modal bottom sheets onto `HospitalFormSheetScaffold` and `HospitalFormSectionHeader`.
- **Coding & Fee Books & Business Profile** (`lib/features/phase2/presentation/pages/coding_fee_books_screen.dart`, `lib/features/settings/business_profile_screen.dart`):
  - Redesigned `CodingFeeBooksScreen` across `Codes`, `Fee Books`, and `Mapping` tabs with `ChoiceChip` filters, `Clear Filters` empty states, `_buildCodeCard`, `_buildFeeBookCard`, `_buildMappingCard`, `_CodeMapCell`, `HospitalDetailSheet.show`, and `HospitalFormSheetScaffold` modals (`New Fee Book`, `Map Clinical Codes`), and standardized `BusinessProfileScreen` across `Light`, `Dark`, and `Pure Dark`.
- **Hospital Branches & Branch Dashboard** (`lib/features/admin/presentation/pages/hospital_branches_screen.dart`, `lib/features/dashboard/presentation/screens/hospital_dashboard_screen.dart`, `lib/features/dashboard/presentation/widgets/appointment_calendar_card.dart`):
  - Enhanced `HospitalBranchesScreen` with a 2-line subtitle, `_ActiveBranchBanner` (`CURRENT WORKSPACE` + quick `Open` CTA), clearable search, `All Clinics` / `Main` / `Branches` filter pills, safe `_BranchItem.fromDynamic` parsing, and `_BranchDirectoryCard` tiles with `MAIN` / `ACTIVE` `HospitalStatusBadge`s and chevrons.
  - Upgraded `HospitalDashboardScreen` and `AppointmentCalendarCard` with `Pure Dark` container/border parity, overflow-safe hero badge & revenue chart headers, quick `Schedule` / `Visits` hero buttons, and a themed `Branch Schedule` calendar bottom sheet.

#### 🐛 Fixed
- **Witte Scanner Dropdown Assertion** (`lib/features/phase2/presentation/pages/witte_scanner_screen.dart`):
  - Added the `Score ≥ 70` option and guarded `_ScannerParamChip<T>` against duplicate or missing `DropdownButton` values when launched from `WitteScannerBottomDockBar` with `min_score: 70`.
- **Doctor List Build-Phase `Obx` & Branch Dashboard `AppBar` Layout** (`lib/features/admin/presentation/pages/doctor_screen.dart`, `lib/features/admin/presentation/pages/doctor_list_management.dart`, `lib/features/dashboard/presentation/screens/hospital_dashboard_screen.dart`):
  - Deferred `getDoctorListData` calls in `DoctorScreen` and `DoctorlistManagement` with `WidgetsBinding.instance.addPostFrameCallback` to prevent `setState() or markNeedsBuild() called during build`.
  - Wrapped `HospitalDashboardScreen` loading/error/empty states in `Scaffold(appBar: _buildFallbackAppBar)` to eliminate unbounded-height `RenderFlex` errors.

#### 🧪 Verified & Widget Tests
- **Tests Added / Updated** (`test/ui/staff_dashboard_ui_test.dart`, `test/ui/super_admin_screens_ui_test.dart`, `test/ui/admin_remaining_screens_ui_test.dart`, `test/ui/doctor_screens_ui_test.dart`):
  - Added `staff_dashboard_ui_test.dart` and `super_admin_screens_ui_test.dart` across `Light`, `Dark`, and `Pure Dark` themes.
  - Expanded `admin_remaining_screens_ui_test.dart` for Doctor/Staff/Inventory/Pharmacy hub & list screens, `CodingFeeBooksScreen`, `BusinessProfileScreen`, `HospitalBranchesScreen`, and `HospitalDashboardScreen`, and added `min_score: 70` navigation coverage in `doctor_screens_ui_test.dart`.
- **Verified Checks**:
  - `flutter analyze` across modified files: **0 issues found**.
  - `flutter test test/ui`: **79 / 79 tests passed**.
