# Witte Dental Practice Management System (PMS)

<div align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart">
  <img src="https://img.shields.io/badge/Laravel-FF2D20?style=for-the-badge&logo=laravel&logoColor=white" alt="Laravel">
  <img src="https://img.shields.io/badge/MySQL-005C84?style=for-the-badge&logo=mysql&logoColor=white" alt="MySQL">
  <img src="https://img.shields.io/badge/Version-1.0.1%2B2-145BD9?style=for-the-badge" alt="Version">
</div>

## 🏥 Overview

Witte Dental PMS is a comprehensive, multi-tenant SaaS solution designed specifically for dental practice management. Built with Flutter for cross-platform mobile applications (Android & iOS) and Laravel for robust backend services, it provides a complete ecosystem for managing dental clinics, hospitals, and multi-location practices.

## ✨ Key Features

### 🔐 Multi-Level Authentication System
- **Super Admin**: Platform-wide management for Witte company employees
- **Business Admin**: Hospital/clinic owners with business management capabilities
- **Doctor, Staff & Patient Access**: Unified enhanced login for Doctors, category-scoped Staff, and Patients (including family member profile lookup) with role-based permissions
- **Enterprise Session Security**: Biometric unlock (`Face ID` / Fingerprint), Two-Factor Auth (TOTP QR & recovery codes), auto-lock inactivity timeout, and OS App-Switcher privacy shield

### 📊 Comprehensive Dashboard System
- **Business Dashboard & HQ Command**: Overview of all hospital branches with key metrics and owner-level cross-branch KPIs
- **Hospital Dashboard**: Individual hospital analytics with real-time KPIs
- **Appointment Delay Tracking**: Monitor and manage appointment delays
- **Revenue Analytics**: Financial insights, date-range charts, and Paid/Unpaid payment statistics
- **Clinical & Visit Timelines**: Animated Historical Visit Timeline on Patient Home and Clinical Activity Timelines across Admin, Doctor, and Staff dashboards

### 🏥 Multi-Hospital Management
- Support for multiple hospital branches under one business (`X-Business-ID` / `X-Hospital-ID` headers)
- Individual hospital settings and configurations
- Centralized patient, inter-branch referral, flying roster, and staff management across locations

### 🦷 Clinical Charting, Imaging & Operations
- **End-to-End Treatment Workflow**: Diagnosis → Interactive **FDI Odontogram** (`32-Tooth Clinical`, `Graphic`, and `Tooth Table` views + probing depth guide) → Treatment Plan Mapping → Booking → Clinic/Razorpay Payment
- **In-App DICOM Viewer**: Interactive binary radiograph viewer with contrast/brightness controls across Admin, Doctor, Staff, and Patient portals
- **Clinical Operations**: Chairside Queue, Specialty Vitals, Lab Cases, Sterilization Logs (Instrument Packs validation), Supply Chain & FEFO, Coding & Fee Books, and category-filtered Audit Logs
- **AI Assistance & Triage**: **AI Clinical Co-Pilot** (slash commands & citations) and **Witte Scanner** (configurable bottom dock triage)

### 👥 User Management
- **Patient Management**: Complete patient records, medical reports, DICOM scans, family profiles, memberships, loyalty wallet, and visit timeline
- **Doctor Management**: Staff scheduling, performance tracking, earnings, and payslips
- **Staff Management**: Category-scoped role-based access control across branches
- **Appointment Scheduling**: Advanced booking, `Open` appointment rescheduling, past-date/schedule guards, standby waitlist, tele-dentistry, and delay notifications

### 💳 Integrated Payment System
- Razorpay integration for secure online payments (procedures, prescriptions, and memberships)
- Multi-mode clinic payment recording (Cash, Card, UPI) with partial payments, discounts, and GST calculation (`GstCalculator`)
- Payment tracking, Paid/Unpaid analytics, billing statements, and Staff/Doctor payslip generation

### 📱 Communication Features
- WhatsApp Business API integration for patient notifications
- Automated appointment reminders and delay alerts
- Firebase Cloud Messaging (FCM) push notifications and local device alerts

## 🏗️ Architecture

### Frontend (Flutter)
```
lib/
├── app/
│   └── routes/                 # App routing configuration (AppPages + RoleMiddleware)
├── core/
│   ├── config/                # Environment & Hive configuration
│   ├── constants/             # App constants, API endpoints (api_endpoints.dart), assets & storage keys
│   ├── controllers/           # Global state management (Theme, Network, Language)
│   ├── handlers/              # Centralized error handling
│   ├── localization/          # GetX localization (en_US, ta_IN)
│   ├── middleware/            # Auth & Role/Staff-category RBAC middleware
│   ├── navigation/            # RoleBasedNavigation drawer & module mapping
│   ├── services/              # ApiServices (Dio), OfflineSyncService, SecurityService, VersionCheckService, FirebaseService, LocalNotificationService
│   ├── storage/               # Local data storage (Hive)
│   ├── theme/                 # Light, Dark, and Pure Dark (#000000) themes
│   └── utils/                 # GstCalculator, TreatmentFormatter, HapticUtils
├── features/
│   ├── accounts/              # Accounting repositories
│   ├── admin/                 # Admin dashboard, appointments, billings, branches, doctors, inquiries, inventory, patients, pharmacy, settings, staff
│   ├── appointments/          # Appointment models & services
│   ├── auth/                  # Authentication module (Staff/Doctor/Admin + Patient lookup)
│   ├── clinical_ops/          # Chairside queue, lab cases, sterilization logs, audit logs
│   ├── dashboard/             # Hospital dashboards
│   ├── dicom/                 # Pure-Dart DICOM parser & viewer
│   ├── doctors/               # Doctor dashboard, appointments & earnings
│   ├── hospital/              # Multi-branch hospital repositories
│   ├── inventory/             # Inventory data services
│   ├── notifications/         # Notification models & repositories
│   ├── onboarding/            # Onboarding walkthrough
│   ├── patients/              # Patient portal, animated visit timeline, family & payments
│   ├── payments/              # Razorpay payment checkout helper
│   ├── payroll/               # Admin payslip generator & PDF payslip viewer
│   ├── pharmacy/              # Pharmacy data services
│   ├── phase2/                # HQ Command, Referrals, Supply Chain, Loyalty & Memberships, Tele-Dentistry, Waitlist, Specialty Vitals, Flying Roster, Coding & Fee Books, AI Co-Pilot, Witte Scanner
│   ├── saas/                  # SaaS multi-tenant data services
│   ├── settings/              # Profile & Security (2FA, biometrics, account deletion), Business Profile, Legal Documents
│   ├── shared/                # Shared widgets (AppLogoDrawerButton, RoleBasedDrawer, AdminBottomNavBar, HospitalThemeModePicker, NetworkBannerHost, SecurityGateWidget, DedicatedTimelineScreen)
│   ├── splash/                # Splash & initial route checks
│   ├── staff/                 # Staff dashboard & management
│   ├── superadmin/            # Super Admin SaaS dashboard & notifications
│   └── treatments/            # 32-Tooth FDI Odontogram, diagnosis, mapping, booking & payments
└── main.dart                  # App entry point
```

### Backend (Laravel)
- RESTful API architecture
- Multi-tenant database design
- Sanctum / token authentication
- Role & staff-category based access control
- Real-time notifications (FCM + WhatsApp Business API)

## 🚀 App Workflow

### 1. Authentication Flow

#### Super Admin Login
```
/api/superadmin/login (and /api/enhanced/login)
├── Platform-wide access
├── Business management
├── Subscription oversight
└── System administration
```

#### Business Admin Login
```
/api/admin/login (and /api/enhanced/login)
├── Business dashboard access
├── Hospital management
├── Staff and patient oversight
└── Financial analytics
```

#### Staff/Doctor/Patient Login
```
/api/login (and /api/enhanced/login + /api/check_patient_mobile)
├── Role-based dashboard
├── Hospital-specific access
├── Appointment management
└── Patient records (role-dependent)
```

### 2. Dashboard Navigation

#### Business Admin Workflow
```
Business Dashboard
├── Overview Statistics
│   ├── Total Hospitals
│   ├── Total Patients
│   ├── Staff Members
│   └── Today's Appointments
├── Hospital Branches
│   ├── Main Branch (⭐)
│   │   └── Click → Hospital Dashboard
│   └── Branch Locations
│       └── Click → Individual Analytics
└── Business Management
    ├── Settings Configuration
    ├── Payment Integration
    └── WhatsApp & AI Setup
```

#### Hospital Dashboard Workflow
```
Hospital Dashboard (/api/dashboard/home?hospital_id=1)
├── Real-time KPIs
│   ├── Patient Statistics
│   ├── Appointment Metrics
│   ├── Revenue Analytics
│   └── Staff Performance
├── Appointment Management
│   ├── Today's Schedule
│   ├── Upcoming Appointments
│   └── Delay Tracking
├── Patient Analytics
│   ├── Demographics
│   ├── Retention Rates
│   └── Treatment History
└── Financial Insights
    ├── Monthly Revenue
    ├── Payment Collection
    └── Outstanding Dues
```

### 3. User Management Flow

#### Patient Management
```
Patient Module
├── Registration
│   ├── Personal Information
│   ├── Medical History
│   └── Contact Details
├── Appointment Booking
│   ├── Doctor Selection
│   ├── Time Slot Booking
│   └── Treatment Planning & Odontogram
└── Records Management
    ├── Treatment History & Visit Timeline
    ├── DICOM Radiographs & Reports
    ├── Billing Records & Razorpay
    └── Communication Logs
```

#### Doctor/Staff Management
```
Staff Module
├── Profile Management
│   ├── Credentials
│   ├── Specializations
│   └── Schedule Settings
├── Appointment Management
│   ├── Daily Schedule & Chairside Queue
│   ├── Patient Consultations
│   └── Treatment Plans
└── Performance Analytics & Payroll
    ├── Patient Satisfaction
    ├── Appointment Statistics
    └── Earnings & Payslips
```

### 4. Appointment Delay Management

```
Delay Tracking System
├── Real-time Monitoring
│   ├── Scheduled vs Actual Times
│   ├── Delay Notifications
│   └── Patient Communication
├── Analytics Dashboard
│   ├── On-time Percentage
│   ├── Average Delay
│   └── Peak Delay Hours
└── Automated Actions
    ├── WhatsApp Notifications
    ├── Rescheduling Options
    └── Compensation Tracking
```

### 5. Payment Integration Workflow

```
Payment System (Razorpay)
├── Configuration
│   ├── API Key Setup
│   ├── Webhook Configuration
│   └── Security Settings
├── Transaction Processing
│   ├── Online Payments (Procedures, Prescriptions, Memberships)
│   ├── Clinic Payment Recording & Discounts
│   └── Receipt & GST Calculation
└── Analytics
    ├── Paid / Unpaid Patient Stats
    ├── Pending Payments
    └── Revenue Trends
```

## 🛠️ Technical Implementation

### State Management
- **GetX**: Reactive state management
- **Obx Widgets**: Real-time UI updates
- **Controllers**: Business logic separation

### Data Persistence
- **Hive**: Local storage for offline capability
- **FlutterSecureStorage**: Encrypted token & biometric storage
- **Cache Strategy**: Optimized data loading

### API Integration
- **Dio**: HTTP client with tenant-header & retry interceptors
- **Error Handling**: Centralized error handler & `ApiServices.friendlyError`
- **Offline Sync**: `OfflineSyncService` exponential backoff replay queue

### UI/UX Features
- **Theme System**: Light, Dark, **Pure Dark (`#000000`, default)**, and System modes with centered icon-only switcher
- **Responsive Design**: Adaptive layouts with display-density scaling & Android 3-button nav-bar safe insets
- **Material Design**: Modern UI components with branded `AppLogoDrawerButton` navigation
- **Custom Colors**: Brand-consistent theming with borderless edge-to-edge Android Adaptive Icons & iOS `AppIcon` assets

## 🎨 Design System

### Color Palette
```dart
Primary Colors:
- Sea Blue: Color(0xFF07BDFF)
- Deep Blue: Color(0xFF145BD9)
- Pure Dark Surface: Color(0xFF000000)

Theme Integration:
- Automatic theme adaptation (Light, Dark, Pure Dark OLED, System)
- Context-aware color usage
- Accessibility compliance
```

### Typography
- Material Design typography scale
- Theme-aware text styling
- Consistent font weights and sizes

## 🔧 Getting Started

### Prerequisites
- Flutter SDK (`3.50+`)
- Dart SDK (`3.14+`)
- Android Studio / Xcode (`iOS 15.0+`) / VS Code
- Laravel Backend Setup

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/macincode/witte-dental.git
   cd witte-dental
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   cd ios && pod install && cd ..
   ```

3. **Configure API endpoints**
   ```dart
   // lib/core/constants/api_endpoints.dart
   static const String baseUrl = String.fromEnvironment(
     'API_BASE_URL',
     defaultValue: 'https://witteapp.macincode.com/api',
   );
   ```

4. **Run & verify the application**
   ```bash
   flutter analyze lib/ test/
   flutter test test/ui/
   flutter run
   ```

## 📱 User Experience Features

### Navigation
- **App Brand Logo Drawer**: Top-left Witte logo opens the role-based drawer; pushed detail screens use standard Back navigation
- **Double-tap to exit**: Prevents accidental app closure
- **Logout confirmation**: Secure session management
- **Role-based routing**: Automatic dashboard selection with `RoleMiddleware`

### Offline Capability
- **Local data caching**: Hive storage integration
- **Sync on reconnection**: Automatic queued mutation sync via `OfflineSyncService`
- **Offline indicators**: Non-intrusive keyboard-safe `NetworkBannerHost` connectivity bar

### Performance Optimizations
- **Lazy loading**: Efficient memory usage
- **Image caching**: Faster load times (`cached_network_image`)
- **Background sync**: Seamless data updates

## 🔒 Security Features

- **Bearer & Encrypted Token Storage**: Secure token-based auth (`FlutterSecureStorage` + Hive)
- **Biometric & 2FA Authentication**: Fingerprint / Face ID unlock, TOTP QR setup, recovery codes & device session revocation
- **App-Switcher Privacy Shield**: Android `FLAG_SECURE` and iOS `SceneDelegate` blur overlay (`privacyOverlay`)
- **Role-based Access**: Granular permission & staff-category control
- **Session & Version Governance**: Configurable inactivity auto-lock and backend/Remote Config minimum version check (`VersionCheckService`)
- **Release Hardening**: Android R8 obfuscation, keystore signing guard, zero Advertising ID (`AD_ID`) collection

## 📊 Analytics & Reporting

### Business Intelligence
- **Revenue Analytics**: Financial performance tracking & date-range charts
- **HQ Command & Branch KPIs**: Cross-branch executive & per-hospital statistics
- **Patient Demographics**: Population insights & Paid/Unpaid patient metrics
- **Appointment Analytics**: Scheduling efficiency & delay tracking
- **Staff Performance**: Productivity metrics & payroll reporting

### Real-time Dashboards
- **Live KPIs**: Instant metric updates
- **Interactive Charts**: Visual data representation (`fl_chart`)
- **Export Capabilities**: PDF payslips (`pdf` / `printing`) & sharable reports

## 🚀 Implemented Roadmap & Future Enhancements

- [x] **Telemedicine Integration**: Tele-Dentistry video consultations & recall tracking
- [x] **Mobile Payments**: Razorpay online checkout & multi-mode clinic payments
- [x] **Patient Portal**: Self-service bookings, Visit Timeline, Family switcher, DICOM & Prescriptions
- [x] **Digital Odontogram & DICOM**: Interactive 32-tooth FDI charting & in-app radiograph viewer
- [x] **AI Clinical Co-Pilot & Scanner**: Conversational clinical/patient assistant & branch triage dock
- [ ] **AI-powered Predictive Analytics**: Predictive demand & patient churn insights
- [ ] **Advanced Custom Report Builder**: Custom scheduled multi-branch PDF/CSV exports

## 🤝 Contributing

We welcome contributions! Please read our contributing guidelines and submit pull requests for any improvements.

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 📞 Support

For support and queries:
- Email: support@witte.macincode.com
- Privacy Policy: https://witte.macincode.com/privacy
- Terms of Service: https://witte.macincode.com/terms-of-service
- Account Deletion: https://witte.macincode.com/delete-account

---

<div align="center">
  <p><strong>Built with ❤️ for the dental community</strong></p>
  <p>© 2026 Witte Dental Solutions. All rights reserved.</p>
</div>
