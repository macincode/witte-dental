# Witte Dental Mobile App — QA Testing Guide & Changelog

**Build Version:** `1.0.1+2`  
**Platform:** Android & iOS (Flutter Mobile Application)  
**Scope:** End-to-end summary of new features, web-parity workflows, UI/UX updates, bug fixes, and security hardening ready for QA re-testing across all user roles (Super Admin, Admin / Branch Admin, Doctor, Staff, and Patient).

---

## 1. Major New Features & Web-Parity Workflows

### 1.1 Full Clinical Treatment Workflow (Diagnosis → Tooth Chart → Treatment Plan → Booking → Payment)
The complete clinical treatment lifecycle is now available in mobile with role-aligned access:

- **Role Access Rules**
  - **Super Admin, Admin, Doctor, and Admin Staff:** Full clinical management access to record diagnoses, build interactive tooth charts, map treatment plans/procedures/methods/pricing, edit or remove planned treatments, book procedure appointments, and record clinic payments or initiate Razorpay checkout.
  - **Non-Admin Clinical Staff (Clinical Assistant, Laboratory, Radiology, Pharmacist):** Read-only access to patient diagnosis and treatment records.
  - **Patient:** Read-only access to their own diagnosis findings, tooth chart, and mapped treatment plans, plus the ability to book appointments directly against planned treatments and pay pending treatment dues online via Razorpay.

- **3-Step Patient Diagnosis & Treatment Tab (inside Patient Details / My Details)**
  1. **Diagnosis:** Select general dentistry conditions and tooth-specific findings across an interactive FDI Odontogram supporting three view modes:
     - **32-Tooth Clinical:** Interactive 32-tooth clinical charting available for all patient ages (including pediatric patients) with probing depth controls and clinical categories (Periodontal, Pathology, Restorative, Endodontics, Prosthetics/Surgery).
     - **Graphic:** Visual upper and lower arch view (adapts for pediatric patients when applicable).
     - **Tooth Table:** Structured tabular view of recorded tooth findings.
  2. **Treatment Plan Mapping:** Cascading selection of Treatment Plan → Procedure → Treatment Method & Pricing with quantity/discount/amount breakdown.
  3. **Treatment Summary & Actions:** View all mapped procedures, edit or delete mappings (for authorized clinical roles), book appointments against a planned treatment, or collect/pay due amounts.

- **Treatment-Linked Appointment Booking & Payment**
  - Doctors, Admins, Admin Staff, and Patients can schedule appointments linked directly to a patient's mapped treatment procedures.
  - Payment collection supports recording clinic payments (Cash, Card, UPI, etc., including percentage or flat discounts and partial payments) as well as online Razorpay payment with updated due/paid balances.

---

### 1.2 Appointment Rescheduling & Booking Guards
- **Reschedule Open Appointments:** Appointments in `Open` status now include a **Reschedule** option allowing selection of a new date and time.
- **Active Doctors & Branch Refresh:** Appointment booking dropdowns automatically reload fresh patient and doctor data for the currently active branch and filter out inactive doctors.
- **Past-Date Guard:** Past dates are blocked from new appointment or reschedule date selection.

---

### 1.3 In-App DICOM Viewer
- Patient and clinical users can open and view DICOM imaging files directly inside an in-app viewer sheet from the patient's Medical Reports / DICOM tab (for Admin, Doctor, Staff, and Patient logins) rather than seeing only an unviewable file list.

---

### 1.4 Historical Visit Timeline & Role Navigation
- **Patient Home Visit Timeline:** Patients see their Historical Visit Timeline directly on the Home tab with animated timeline connectors, bottom navigation for key patient services, and remaining items in the side navigation drawer.
- **Doctor & Staff Activity Timelines:** Added clinical activity timelines to Doctor and Staff dashboards for quick visibility into daily clinical schedules and activities.

---

### 1.5 App Brand Logo Navigation Header
- Replaced the top-left hamburger menu button (`☰`) across dashboards and drawer-enabled screens with the **Witte Dental app logo**.
- **Expected Behavior:**
  - Tapping the app logo at the top-left of any dashboard or top-level drawer screen opens the role-based navigation drawer.
  - Navigating deeper into pushed detail screens continues to display the standard Back arrow so users can navigate back normally.

---

## 2. QA Issues Fixed & Re-Test Checklist

### 2.1 Admin & Branch Management Fixes
1. **Paid & Unpaid Patient Payment Statistics**
   - *Fix:* Accounts & Billings now accurately calculates and displays Paid Patients and Unpaid patient counts along with filter chips (`All`, `Paid`, `Unpaid`), paid/due amounts, and registered patients with no recorded payments yet.
2. **Branch 2 Appointment Booking ("Already Created" False Error)**
   - *Fix:* Resolved the bug where Branch 2 Admins saw a false duplicate-appointment error when no prior appointment existed (including `0/0` slot responses). Booking now completes properly and displays branch-specific patients and doctors (including shared branch patient visibility).
3. **Branch 2 Dashboard & Multi-Branch Access**
   - *Fix:* Fixed Branch 2 Admin dashboard loading and resolved "Access denied" errors across patient, doctor, staff, and clinic modules.
4. **Admin Payslip Generation & Doctor Selection**
   - *Fix:* Added payslip generation support for Admin login, fixed the issue where selecting another doctor defaulted back to the first doctor in the list, and prevented duplicate payslips from being generated repeatedly for the same doctor/period.

### 2.2 Staff & Doctor Module Fixes
5. **Branch 2 Staff Module Permissions**
   - *Fix:* Normalized branch-specific staff category/role names (e.g., Admin Staff, Clinical Assistant, Laboratory, Radiology, Pharmacist, Auditor) so Branch 2 Staff receives the exact same module access as Main Branch Staff.
6. **Doctor Earnings & Payslip Loading**
   - *Fix:* Added payroll endpoint fallback in Doctor Earnings / Payslips so payslips load reliably even when the primary doctor payslip endpoint returns no records.
7. **Doctor & Staff Creation Validations**
   - *Fix:*
     - Enforced 10-digit Mobile number and 12-digit Aadhaar validation.
     - Added date picker for Date of Birth and automatic Age calculation from DOB (Add Patient & Add Doctor).
     - Fixed the false `"Mobile number already registered"` toast appearing after successfully creating a new Doctor or Staff record.
8. **Role Categories vs. Staff List / Department vs. Doctor List**
   - *Clarification & Cleanup:* Role Categories and Departments group users by role/department alongside full directory management.
9. **First-Time Login Stability (Doctor / Staff)**
   - *Fix:* Resolved initial load errors triggered on first login without requiring a manual reload.

### 2.3 Clinical Ops, Pharmacy, Inventory & Patient Profile Fixes
10. **Patient Appointment Booking UI Overflow (33px)**
    - *Fix:* Adjusted booking form layout so the screen renders cleanly without horizontal/bottom pixel overflow on smaller viewports.
11. **Patient Profile Tab Counts Refresh**
    - *Fix:* All patient profile tab counts now update immediately once patient data finishes loading, without needing to tap into the Visits tab first.
12. **Lab Cases Patient Dropdown**
    - *Fix:* Lab Cases dropdown displays patient names clearly alongside patient context instead of showing only mobile numbers.
13. **Sterilization Logs Required Fields & Bottom Sheet Layout**
    - *Fix:* Aligned Instrument Packs validation with the web application and reorganized detail bottom sheets so all fields plus the Edit Record and Delete actions are fully visible and reachable.
14. **Audit Logs Category Filter**
    - *Fix:* Added category filtering for Audit Logs in Clinical Operations.
15. **Pharmacy & Inventory Sync / Add Item**
    - *Fix:* Added Stock Quantity field when creating pharmacy items, synced pharmacy medicine lists with web data, and fixed exceptions when adding Inventory or Pharmacy items.
16. **Light Theme Contrast & Flutter Layout Fixes**
    - *Fix:* Fixed unreadable text in Light Theme across cards/forms, fixed `ListTile` / language selector Material splash assertion error, and resolved `MaterialLocalizations` / `RenderFlex` overflow crashes on scrollable headers and action bars.

---

## 3. Security, Privacy, Offline & Store Readiness Enhancements

- **App-Switcher Privacy Screen:** Masks/obscures sensitive patient and clinic screens when the app moves into the OS multitasking/recent apps switcher.
- **Release Hardening & Signing:** Enabled Android ProGuard/R8 code shrinking & obfuscation, proper release keystore signing (Play Store compliant), and iOS binary hardening.
- **Offline Mutation Queue & Network Status Banner:**
  - Non-intrusive top connectivity banner shows Offline mode, Degraded connectivity, or Syncing status (`Offline mode • Working with cached data`, queued change count, and automatic sync upon reconnection using exponential backoff).
- **Force Update & Version Gating:** Supports backend-driven minimum supported version enforcement (`min_app_version` check) when critical updates are required.
- **Haptic Feedback & Gestures:** Tactile feedback on key user actions along with pull-to-refresh and swipe support.
- **Legal Documents & Store Compliance:**
  - Updated **Privacy Policy**, **Terms of Service**, and **Account Deletion** screens with full, theme-adaptive (Light & Dark mode) detailed content accessible from Profile & Security.
  - Removed Advertising ID (`AD_ID` / AdServices) permissions from the Android manifest so the app does not collect or rely on Advertising ID.

---

## 4. Recommended QA Re-Test Scenarios

| Area | What to Verify | Expected Result |
| --- | --- | --- |
| **Navigation & Branding** | Open Admin, Doctor, Staff, and Patient dashboards; open a detail screen | Top-left shows Witte logo; tapping logo opens navigation drawer; detail screens show Back arrow |
| **Admin Billing** | Open Accounts & Billings → Patient Payments | Paid & Unpaid counters match patient totals; `All` / `Paid` / `Unpaid` filters work; Razorpay & cash recording succeed |
| **Branch 2 Admin** | Switch/login as Branch 2 Admin → book new appointment | Patient & Doctor lists reflect Branch 2; no false "already created" error; booking succeeds |
| **Appointment Reschedule** | Open an `Open` appointment → tap **Reschedule** | Date picker blocks past dates; time updates cleanly and refreshes appointment list |
| **Diagnosis & Tooth Chart** | Open Patient Details → Diagnosis & Treatment tab (adult & child patients) | All 3 views (`32-Tooth Clinical`, `Graphic`, `Tooth Table`) work for all ages; mapping → booking → payment completes end-to-end |
| **Staff Access (Branch 2)** | Login as Branch 2 Staff (Admin / Clinical / Lab / Radiology / Pharmacist) | Same module permissions as Main Branch for matching staff role category |
| **Doctor Earnings & Admin Payslip** | Login as Doctor → open Earnings/Payslips; login as Admin → generate payslip for selected Doctor | Doctor sees payslips cleanly; Admin generates slip for the exact chosen doctor without duplicate creation |
| **Patient Booking & Timeline** | Login as Patient → check Home Visit Timeline & Book Appointment | Timeline animates cleanly; booking screen shows zero pixel overflow; treatment-linked booking & Razorpay payment work |
| **DICOM Viewer** | Open patient Medical Reports / DICOM in Admin, Doctor, Staff, and Patient logins | DICOM files open and render inside the viewer sheet |
| **Sterilization & Lab Cases** | Create Lab Case; view/edit Sterilization Log bottom sheet | Lab dropdown shows patient names; Instrument Packs validates properly; Edit & Delete buttons are fully visible |
| **Light/Dark Theme & Legal Docs** | Toggle Light/Dark mode and open Privacy Policy, Terms of Service, Account Deletion | All text is crisp and readable in both themes; no ListTile or overflow warnings |
| **Offline & App Switcher** | Toggle Airplane mode during edits, then reconnect; open OS Recent Apps switcher | Offline banner appears and auto-syncs on reconnect; recent-apps preview blurs/hides sensitive content |

---

## 5. Additional Updates & Store Release Polish (Dec 12 – Dec 17, 2026)

### 5.1 Phase 2 Enterprise & Patient Engagement Suite
- **AI Clinical Co-Pilot (`WitteCopilotScreen`) & Witte Scanner (`WitteScannerScreen`):** Added conversational clinical/patient assistant with slash commands & citations, plus configurable **Witte Scanner Bottom Bar** toggle in Settings.
- **Enterprise Modules:** Added **HQ Command** (owner cross-branch overview), **Inter-Branch Referrals**, **Supply Chain & FEFO**, **Chairside Queue**, **Clinical Safety Alerts**, **Specialty Vitals** (standalone + embedded tab), **Flying Roster & Shift**, **Coding & Fee Books**, **Tele-Dentistry**, **Standby Waitlist**, **Memberships & Loyalty Wallet** (side-scrollable plan cards wired directly to payment checkout), and **Dedicated Clinical Timeline**.
- **Billing & Clinical Refinements:** Added date-range filtering & summary charts to Admin Billings, clinic prescription payment support, GST calculator (`GstCalculator`), probing-depth guide dialog in Tooth Chart, locked-doctor indicators, and DICOM contrast controls.

### 5.2 Theme, Density, Icons & iOS `UIScene` Readiness
- **Pure Dark Default & Centered Icon Theme Picker:** Set **Pure Dark (`#000000`)** as default, removed theme buttons from AppBars, and replaced empty-label theme chips in Settings with a centered icon-only **HospitalThemeModePicker**. Added viewport density compensation in `main.dart` for Standard-density Android screens and Android 3-button nav-bar safe insets in `RoleBasedDrawer`.
- **iOS `UIScene` Migration & Keyboard Fix:** Migrated `SceneDelegate.swift`, `AppDelegate.swift`, and `Info.plist` to `FlutterSceneDelegate` + `FlutterImplicitEngineDelegate`, replaced the blocking screen-capture view with a non-interactive app-switcher blur (`privacyOverlay`), and fixed `NetworkBannerHost` (`Column -> Expanded`) so banner toggles never dismiss the keyboard.
- **Borderless App Icons (Android & iOS):** Added Android Adaptive Icons (`mipmap-anydpi-v26/ic_launcher.xml`, full-bleed vector `ic_launcher_background.xml`, safe-zone `ic_launcher_foreground.png`) and regenerated full-bleed opaque legacy `ic_launcher.png` + 21 iOS `AppIcon` PNGs with zero white borders.

### 5.3 Customer Release Cleanup & Automated UI Tests
- **Customer Cleanup:** Removed internal `Send Test Notification` / `Test Local Notification` buttons, unused demo credential strings, hidden `/app-icon-settings` route, duplicate drawer entries (`Vitals & Specialty`, `Flying Roster & Shift`), and `Coding & Fee Books` from the Patient drawer; obscured Gemini API keys and replaced raw exception snackbars with `ApiServices.friendlyError`.
- **UI Test Suite:** Added `test/ui/` widget tests across Admin, Doctor, Patient, Login, Onboarding, Splash, Navigation & Theme Picker (`32/32` passing).
