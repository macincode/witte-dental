# Witte Dental Flutter Mobile App - Feature Implementation Plan & Status

**Version 1.0.1+2** (`Flutter 3.50+` / `Dart 3.14+`) — Multi-Role Mobile Application & Patient Portal for Dental Practice Management

This document outlines the mobile-specific features implemented and planned in the Flutter app (Android & iOS), adapted from and extending the comprehensive backend system. While originally scoped for clinic staff, the unified mobile app now serves **all five roles** — Super Admin, Admin / Branch Admin, Doctor, Staff, and Patient.

## Mobile App Scope & Platform Reach

### **Target Users**
- **Primary**: Dental Staff (Doctors, Clinical Assistants, Lab, Radiology, Pharmacists, Auditors, Support)
- **Secondary**: Super Admin & Business / Branch Admin Managers
- **Patients**: Integrated **Patient Portal** (Home Visit Timeline, Family Switcher, Self/Treatment Booking, DICOM Viewer, Prescriptions, Razorpay/Due Payments, Memberships & Loyalty)

### **Mobile-Specific Constraints**
- Limited screen real estate - prioritize essential features (including display-density compensation & compact cards)
- Touch-first interface design
- Offline capability for critical functions (`OfflineSyncService` + `HiveService`)
- Battery optimization considerations
- Network connectivity variations (`NetworkBannerHost`)

### **Key Mobile Features Added**
- ✅ Biometric authentication (`Face ID` / Fingerprint) & TOTP Two-Factor Auth
- ✅ App-Switcher privacy shield (Android `FLAG_SECURE` & iOS `SceneDelegate` blur)
- ✅ Photo & PDF documentation for treatments, medical reports & payslips
- ✅ In-app DICOM radiograph viewer (`DicomViewerSheet`)
- ✅ Push notifications (FCM) & local alerts
- ✅ Offline data caching & exponential-backoff mutation sync (`OfflineSyncService`)
- ⏳ Voice notes capability (post-launch roadmap)
- ⏳ Hardware barcode scanning for inventory (post-launch roadmap)

---

## Implementation Status Legend
- ✅ **Implemented (`v1.0.1+2`)** - Shipped across Phase 1, Phase 2 & Store Release
- 🎯 **Phase 1** - Core MVP features (Weeks 1-4)
- 🚀 **Phase 2** - Enhanced & Enterprise features (Weeks 5-8)
- 🔮 **Phase 3** - Advanced clinical & offline features (Weeks 9-12)
- ⏳ **Future** - Post-launch enhancements

---

## 1. Authentication & User Management

### 🎯 **Phase 1 - Core Features** — ✅ Implemented
- **Staff, Doctor, Admin & Patient Login (`LoginPage`)**: Unified enhanced login with Patient family-member mobile lookup
- **Hospital Selection**: Multi-tenant hospital branch switching (`X-Business-ID` / `X-Hospital-ID`)
- **Biometric Login**: Fingerprint / Face ID for quick unlock (`SecurityService`)
- **Session Management**: Auto-lock inactivity timeout (`5`, `15`, `30`, `60` min, `Off`) and session persistence

### 🚀 **Phase 2 - Enhanced Features** — ✅ Implemented
- **Profile Management**: Update patient personal/emergency information (`ProfileSecurityScreen`)
- **Password & Account Governance**: Strong password updates (`validateStrongPassword`) and self-service Account Deletion + Legal Documents
- **Multi-Factor Authentication**: In-app TOTP QR setup (`TotpQrCard`), backup recovery codes, and active device session revocation

---

## 2. Dashboard & Overview

### 🎯 **Phase 1 - Core Features** — ✅ Implemented
- **Today's Overview**: Appointments, revenue, Paid/Unpaid patient metrics, patient count
- **Quick Stats**: Key metrics at a glance + **HQ Command** cross-branch overview for owners
- **Appointment Summary**: Today's schedule overview
- **Notifications**: System alerts, admin notifications, and reminders

### 🚀 **Phase 2 - Enhanced Features** — ✅ Implemented
- **Real-time Updates**: Live dashboard refresh + Branch 2 parity
- **Performance Metrics**: Doctor-specific statistics & Earnings/Payslip fallbacks
- **Revenue Charts**: Interactive financial visualizations (`fl_chart`) & Billing date-range filters
- **Timelines & Quick Actions**: Patient Home **Visit Timeline**, Doctor/Staff **Clinical Activity Timelines**, **Dedicated Clinical Timeline**, `FloatingCopilotFab`, and configurable **Witte Scanner** dock

---

## 3. Appointment Management

### 🎯 **Phase 1 - Core Features** — ✅ Implemented
- **Today's Appointments**: List view with patient details
- **Appointment Details**: Patient info, treatment, notes
- **Status Updates**: Mark as completed, cancelled, delayed, or reschedule
- **Search & Filter**: Find appointments by patient/date/status chips
- **Quick Actions**: View clinical profile, history & treatment links

### 🚀 **Phase 2 - Enhanced Features** — ✅ Implemented
- **Appointment Scheduling**: Create new appointments with active branch doctor schedule & locked-doctor checks
- **Reschedule/Cancel**: Modify `Open` appointments with past-date validation
- **Chairside Queue & Standby Waitlist**: Live floor queue (`ChairsideQueueScreen`) and open-slot waitlist (`WaitlistScreen`)
- **Tele-Dentistry View**: Virtual video consultations & recall schedules (`TeleDentistryScreen`)
- **Appointment Notes**: Add treatment/consultation notes

### 🔮 **Phase 3 - Advanced Features**
- **Recurring Appointments & Conflict Prevention**: ✅ Active schedule & duplicate guards shipped (`Branch 2` fix)
- ⏳ **Drag & Drop Scheduling**: Visual timeline drag-and-drop (planned)

---

## 4. Patient Management

### 🎯 **Phase 1 - Core Features** — ✅ Implemented
- **Patient Search**: Quick patient lookup & compact card density
- **Patient Profile**: Multi-tab patient profile with instant tab count refresh
- **Contact Information**: Enforced 10-digit Mobile, 12-digit Aadhaar, DOB picker + auto-calculated Age
- **Appointment History**: Past visits, timeline & treatments
- **Clinical Safety Alerts**: Medical alert badges on patient headers

### 🚀 **Phase 2 - Enhanced Features** — ✅ Implemented
- **Add/Edit Patient**: Mobile-optimized registration & emergency details edit sheet
- **Patient Photos & Reports**: Profile photos, medical reports upload/viewer, and **In-App DICOM Viewer**
- **Emergency Contacts & Family Switcher**: Family member profiles & emergency contacts
- **Memberships & Loyalty Wallet**: Side-scrollable plan cards wired directly to Razorpay checkout (`LoyaltyMembershipScreen`)

### 🔮 **Phase 3 - Advanced Features** — ✅ Implemented
- **Patient Communication**: WhatsApp Business notifications & Clinic Enquiry
- **Inter-Branch Referrals**: Cross-branch patient referral workflow (`ReferralsScreen`)
- **Patient Timeline**: Complete animated Historical Visit Timeline (`PatientVisitTimelineScreen`)
- ⏳ **OCR Document Scanner**: Automated ID/insurance card text extraction (planned)

---

## 5. Treatment & Clinical Records

### 🎯 **Phase 1 - Core Features** — ✅ Implemented
- **Treatment History**: View past diagnoses & treatments
- **Treatment Plans**: Active mapped treatment plans
- **Prescription View**: Current medications (Doctor, Patient & Admin)
- **Clinical Notes**: Treatment summaries & clinical activity history

### 🚀 **Phase 2 - Enhanced Features** — ✅ Implemented
- **3-Step Treatment Workflow (`PatientDiagnosisTreatmentTab`)**: Diagnosis → Plan → Procedure → Method & Pricing
- **Prescription Management & Payments**: View/manage prescriptions and collect clinic/online prescription payments
- **Treatment Booking & Progress**: Link appointments to treatments (`TreatmentBookingSheet`) & collect dues (`ClinicPaymentSheet`)
- **Lab Cases, Sterilization & Specialty Vitals**: Patient-named Lab Cases, Instrument Packs validation + Edit/Delete bottom sheets, and Specialty Vitals sheets

### 🔮 **Phase 3 - Advanced Features**
- ✅ **Digital Charting (`ToothChartWidget`)**: Interactive **FDI Odontogram** supporting `32-Tooth Clinical` (adult & pediatric), `Graphic`, and `Tooth Table` modes + probing depth guide
- ✅ **Coding & Fee Books**: CDT/ICD code lookup & branch fee books (`CodingFeeBooksScreen`)
- ✅ **AI Clinical Co-Pilot (`WitteCopilotScreen`)**: Slash commands, session history & navigation citations
- ⏳ **Voice Notes**: Audio clinical note dictation (planned)

---

## 6. Financial Management (Full Mobile Coverage)

### 🎯 **Phase 1 - Core Features** — ✅ Implemented
- **Invoice & Statement View**: Display patient invoices, Paid/Unpaid filter chips & statements
- **Payment Status**: Outstanding/paid balances & GST calculation (`GstCalculator`)
- **Daily & Monthly Revenue**: Financial KPIs and billing summary charts
- **Payment History**: Transaction records (including fallback transaction IDs)

### 🚀 **Phase 2 - Enhanced Features** — ✅ Implemented
- **Razorpay & Clinic Payments**: Collect Cash, Card, UPI, partial payments, discounts, and **Razorpay** checkout (procedures, prescriptions & memberships)
- **Payroll & Payslips (`PayslipScreen`)**: Admin payslip generation (exact doctor selection + duplicate guard) and Doctor/Staff payslip PDF download/viewing
- **Date-Range Filtering**: Custom range revenue analytics in `BillingScreen`

### ⏳ **Future** (Advanced Accounting)
- **Expense Entry & Profit Analysis Reports**: Full ledger expense & P&L export workflows

---

## 7. Inventory, Pharmacy & Supply Chain

### 🚀 **Phase 2 - Enhanced Features** — ✅ Implemented
- **Stock Levels**: Current inventory & pharmacy stock management (with Stock Quantity creation/sync)
- **Low Stock Alerts**: Reorder & expiry visibility
- **Quick Stock Update**: Adjust item & medicine quantities
- **Medicine Search**: Web-synced pharmacy items

### 🔮 **Phase 3 - Advanced Features**
- ✅ **Supply Chain & FEFO (`SupplyChainScreen`)**: Multi-branch warehouse tracking & batch expiry governance
- ⏳ **Hardware Barcode Scanner**: Camera/handheld barcode scan lookup (planned)

---

## 8. Communication & Notifications

### 🎯 **Phase 1 - Core Features** — ✅ Implemented
- **Push Notifications**: FCM token registration, appointment reminders & alerts
- **WhatsApp Integration**: Automated clinic appointment reminders, welcome messages, report alerts & payment confirmations
- **In-App Clinic Enquiry & Tele-Dentistry**: Direct patient clinic enquiry and virtual consultations

### 🚀 **Phase 2 - Enhanced Features** — ✅ Partially Implemented
- ✅ **Automated Notifications & Settings Controls**: Toggle appointment/welcome/report/payment notifications in `AdminSettingsScreen` & `ProfileSecurityScreen`
- ⏳ **Custom Bulk Broadcast Campaigns**: Marketing message templates & bulk blast UI (planned)

---

## 9. Reports & Analytics (Mobile-Optimized)

### 🚀 **Phase 2 - Enhanced Features** — ✅ Implemented
- **Daily & Branch Reports**: Appointments, revenue, Paid/Unpaid patients & HQ Command analytics
- **Doctor Performance & Flying Roster**: Doctor stats & cross-branch shift roster tracking (`FlyingRosterScreen`)
- **Patient Analytics**: Demographics & visit timeline history
- **Audit Logs**: Category-filtered audit trail logs

### 🔮 **Phase 3 - Advanced Features**
- ✅ **PDF Export (`PayslipScreen`)**: On-device PDF payslip export & sharing
- ✅ **Custom Date Ranges & Visual Charts**: `BillingScreen` range filters & `fl_chart` graphs
- ⏳ **Spreadsheet (CSV/Excel) Export**: Bulk financial sheet export (planned)

---

## 10. Offline Capabilities

### 🎯 **Phase 1 - Core Features** — ✅ Implemented
- **Offline Patient & Schedule Cache**: Hive cached lists & user state
- **Sync Indicator (`NetworkBannerHost`)**: Keyboard-safe non-intrusive Offline / Degraded / Syncing banner
- **Data Sync (`OfflineSyncService`)**: Exponential-backoff automatic sync upon reconnection

### 🚀 **Phase 2 - Enhanced Features** — ✅ Implemented
- **Queued Offline Mutations**: Captures write actions when offline and tracks pending queue count
- **Retry & Manual Sync Controls**: Top-banner Retry / Sync Now triggers

---

## Technical Implementation Plan (Completed Baseline)

### **Phase 1 (Weeks 1-4): MVP Foundation** — ✅ Completed
```
Week 1: Project Setup & Authentication
- Flutter project initialization, GetX DI, Hive & Secure Storage
- Enhanced Login system + Role & Staff-category RBAC
- Multi-branch hospital selection

Week 2: Core UI & Navigation
- Role-based dashboards, AdminBottomNavBar & AppLogoDrawerButton navigation
- Patient & Appointment directories

Week 3: Patient & Appointment Management
- Patient search, profiles & branch isolation
- Appointment status updates, rescheduling & Dio integration

Week 4: Testing & Polish
- Theme system (Light, Dark, Pure Dark #000000) & UI verification
```

### **Phase 2 (Weeks 5-8): Enhanced & Clinical Features** — ✅ Completed
```
Week 5: Advanced Appointment & Queue Management
- Schedule validation, Chairside Queue, Tele-Dentistry & Standby Waitlist

Week 6: Treatment & Clinical Features
- 3-step Treatment Workflow & 32-Tooth FDI Odontogram (Clinical / Graphic / Table)
- Prescriptions, Lab Cases, Sterilization Logs & In-App DICOM Viewer

Week 7: Financial & Communication
- Accounts & Billing charts, Razorpay checkout, GST calculator & Payslips
- WhatsApp Business API & FCM Push Notifications

Week 8: Multi-Branch Parity & Bug Fixes
- Branch 2 Admin & Staff RBAC parity, Patient Visit Timeline & bug fixes
```

### **Phase 3 (Weeks 9-12): Enterprise, Security & Release (`v1.0.1+2`)** — ✅ Completed
```
Week 9: Enterprise & AI Features
- HQ Command, Inter-Branch Referrals, Supply Chain FEFO, Flying Roster, Coding & Fee Books
- Loyalty & Memberships, AI Clinical Co-Pilot & Witte Scanner

Week 10: Security & Platform Hardening
- App-Switcher Privacy Shield (Android FLAG_SECURE & iOS SceneDelegate blur)
- iOS UIScene lifecycle migration, R8 obfuscation, VersionCheckService

Week 11: Offline Capabilities & Resilience
- OfflineSyncService exponential backoff & keyboard-safe NetworkBannerHost

Week 12: Final Polish & Store Deployment
- Borderless Android Adaptive Icons & 21 iOS AppIcon assets
- Play Store customer release cleanup (v1.0.0+1 live; v1.0.1+2 ready)
- Automated UI widget test suite (32/32 passing in test/ui/)
```

---

## Mobile-Specific Design Considerations

### **UI/UX Principles**
- **Touch-First Design**: Large touch targets, pull-to-refresh, haptic feedback (`HapticUtils`), Android 3-button nav-bar safe insets
- **Material Design**: Consistent Android/iOS experience with `AppLogoDrawerButton` top-left header
- **Pure Dark Mode Default**: OLED `#000000` default plus Dark, Light & System via centered icon-only `HospitalThemeModePicker`
- **Accessibility & Density Scaling**: Automatic viewport density compensation for Standard Android display sizes

### **Performance Optimization**
- **Lazy Loading**: Indexed/tab-visited lazy initialization (`PatientDashboard`, `CustomScrollView` slivers)
- **Image Optimization**: `cached_network_image` + efficient asset icons
- **Memory & Network Management**: Connection pooling, transient retry interceptors & offline caching

### **Security Considerations**
- **Data Encryption**: `FlutterSecureStorage` + Hive persistence
- **Network Security**: HTTPS (`usesCleartextTraffic="false"`), zero `AD_ID` permissions, sanitized error alerts (`ApiServices.friendlyError`)
- **Session Security**: Biometrics, TOTP 2FA, auto-lock timeout & OS App-Switcher privacy shield

---

## API Requirements (`lib/core/constants/api_endpoints.dart`)

### **Core & Enterprise Endpoints Integrated**
```
Authentication & Version:
- POST /api/enhanced/login, /api/admin/login, /api/superadmin/login, /api/login, /api/check_patient_mobile, /api/logout
- GET  /api/app-version

Appointments & Queue:
- GET/POST /api/appointment_list, /api/store_appointment, /api/update_appointment
- /api/clinical-ops/queue/*, /api/waitlist/*, /api/tele-dentistry/*

Patients, Treatments & Imaging:
- GET/POST /api/patient_list, /api/store_patient, /api/patient_profile/{id}
- GET/POST /api/patient_treatment_list, /api/store_patient_treatment_mapping, /api/update_patient_treatment_mapping
- GET /api/dicom/file/{id}/download

Financial & Payroll:
- GET/POST /api/billings, /api/patient-payments, /api/store_clinic_payment, /api/store_clinic_prescription_payment
- GET/POST /api/payslips, /api/generate_payslip

Dashboards & Phase 2 Enterprise:
- GET /api/dashboard/home, /api/admin/dashboard, /api/superadmin/dashboard
- /api/hq/*, /api/referrals/*, /api/supply-chain/*, /api/memberships/*, /api/loyalty/*, /api/specialty-clinical/*, /api/flying-roster/*, /api/coding-fee-books/*, /api/copilot/*, /api/scanner/*
```

---

## Success Metrics

### **Phase 1–3 Verification Criteria (`v1.0.1+2`)**
- ✅ All 5 roles log in, switch branches, and enforce strict permissions across Main & Branch 2
- ✅ Diagnosis → 32-Tooth Chart → Treatment Plan → Booking → Razorpay/Clinic Payment completes end-to-end
- ✅ In-App DICOM Viewer, Patient Visit Timeline, Payslips & WhatsApp/FCM notifications verified
- ✅ Offline queue, App-Switcher privacy shield, Biometrics/2FA & borderless store icons shipped (`flutter analyze lib/ test/`: 0 issues; `flutter test test/ui/`: `32/32` passed)

---

## Resource Requirements

### **Development Team**
- **1 Senior Flutter Developer**: Lead development
- **1 Junior Flutter Developer**: Support development
- **1 UI/UX Designer**: Mobile interface design
- **1 Backend Developer**: API modifications (part-time)

### **Timeline**: 12 weeks (Completed through v1.0.1+2)  
### **Estimated Budget**: $40K-60K

---

**Document Updated**: December 17, 2026  
**Current Version**: `1.0.1+2` (Play Store Live + Next Release Ready)  
**Next Target**: `v1.1.0`
