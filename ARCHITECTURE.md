# Witte Dental PMS Mobile Architecture

**Version:** `1.0.1+2`  
**Stack:** Flutter `3.50+` (Dart `3.14+`) · GetX · Dio · Hive · FlutterSecureStorage · Firebase  
**Targets:** Android (`minSdk 24+`) & iOS (`15.0+`, `UISceneDelegate` lifecycle)

## Folder Structure
```
lib/
├── main.dart                          # Bootstraps Firebase, AppConfig, Hive, GetX services, VersionCheck, ErrorWidget, density scaling & SecurityGateWidget
├── app/
│   └── routes/
│       └── app_pages.dart             # App routing & RoleMiddleware / AdminTabRouteTransition definitions
├── core/
│   ├── config/
│   │   ├── app_config.dart            # Environment config (dev/staging/prod)
│   │   └── hive_config.dart           # Hive setup & adapters
│   ├── constants/
│   │   ├── api_endpoints.dart         # API endpoints & --dart-define=API_BASE_URL override
│   │   ├── app_assets.dart            # Asset image & icon paths
│   │   ├── app_constants.dart         # Global constants, roles, routes & validation rules
│   │   └── storage_keys.dart          # Hive box & settings keys
│   ├── controllers/
│   │   ├── language_controller.dart   # Locale controller (en_US default)
│   │   ├── network_controller.dart    # Connectivity & latency state tracking
│   │   └── theme_controller.dart      # Pure Dark (#000000 default), Dark, Light & System switching
│   ├── handlers/
│   │   └── error_handler.dart         # Centralized HTTP & exception handling
│   ├── localization/                  # AppTranslations, en_us.dart, ta_in.dart
│   ├── middleware/
│   │   └── auth_middleware.dart       # AuthMiddleware & RoleMiddleware (role + staff_category RBAC)
│   ├── navigation/
│   │   └── role_based_navigation.dart # Drawer menus scoped by role, owner status & permissions
│   ├── services/
│   │   ├── app_config.dart            # Runtime AppInfo, Remote Config feature flags & legal URLs
│   │   ├── dio_service.dart           # ApiServices HTTP client (tenant headers, retry, ApiServices.friendlyError)
│   │   ├── firebase_service.dart      # Core, Crashlytics, Analytics, Performance, FCM & Remote Config
│   │   ├── local_notification_service.dart # Local notifications & scheduling
│   │   ├── offline_sync_service.dart  # Offline mutation queue with exponential backoff replay
│   │   ├── security_service.dart      # Biometrics (local_auth), inactivity timeout & OS privacy MethodChannel
│   │   └── version_check_service.dart # Backend /app-version + Remote Config min-version gate
│   ├── storage/
│   │   └── hive_service.dart          # Hive local persistence & auth/branch cache
│   ├── theme/
│   │   └── app_theme.dart             # Material 3 themes (Light, Dark, Pure Dark #000000) & tokens
│   └── utils/
│       ├── gst_calculator.dart        # Clinic/pharmacy GST calculations
│       ├── haptic_utils.dart          # Tactile haptic helpers
│       └── treatment_formatter.dart   # Treatment JSON, billing & date formatters
└── features/
    ├── accounts/                      # Accounting data layer
    ├── admin/                         # Branch Admin home, appointments, billing, branches, doctors, inquiries, inventory, patients, pharmacy, settings, staff
    ├── appointments/                  # Appointment models & services
    ├── auth/                          # Data / Domain / Presentation (LoginPage, AuthController, AuthRepository, User)
    ├── clinical_ops/                  # ChairsideQueueScreen & ClinicalOpsScreen (Lab Cases, Sterilization, Audit Logs)
    ├── dashboard/                     # Hospital dashboard data & analytics
    ├── dicom/                         # Pure-Dart DICOM binary parser & DicomViewerSheet
    ├── doctors/                       # DoctorDashboard, appointments & earnings
    ├── hospital/                      # Hospital branch models & repositories
    ├── inventory/                     # Inventory data services
    ├── notifications/                 # Notification models & repositories
    ├── onboarding/                    # Animated onboarding slides
    ├── patients/                      # PatientDashboard, animated VisitTimeline, PatientMyDetails, bookings & payments
    ├── payments/                      # RazorpayPaymentHelper
    ├── payroll/                       # PayslipScreen (Admin generator + Doctor/Staff PDF viewer)
    ├── pharmacy/                      # Pharmacy data services
    ├── phase2/                        # HQ Command, Referrals, Supply Chain FEFO, Memberships & Loyalty, Tele-Dentistry, Waitlist, Specialty Vitals, Flying Roster, Coding & Fee Books, AI Co-Pilot, Witte Scanner
    ├── saas/                          # SaaS data services
    ├── settings/                      # ProfileSecurityScreen (2FA, biometrics, deletion), BusinessProfileScreen, LegalDocumentScreen
    ├── shared/                        # AppLogoDrawerButton, RoleBasedDrawer, AdminBottomNavBar, HospitalThemeModePicker, NetworkBannerHost, SecurityGateWidget, DedicatedTimelineScreen, MedicalReportsSection
    ├── splash/                        # SplashPage & startup routing
    ├── staff/                         # StaffDashboardScreen & directory
    ├── superadmin/                    # SuperAdminDashboardScreen & AdminNotificationsScreen
    └── treatments/                    # 32-Tooth FDI Odontogram, diagnosis, mapping, booking & clinic payments
```

## Key Principles
- **Feature-First Modular Architecture:** Clear separation between `core/` infrastructure services, `app/routes/` routing guards, and domain-scoped `features/` modules across all 5 user roles.
- **Multi-Tenant Context & Defense-in-Depth RBAC:** Every authenticated `ApiServices` request injects `Authorization`, `X-Business-ID`, and `X-Hospital-ID`; `RoleMiddleware` and `RoleBasedNavigation` enforce role and `staff_category_id` access uniformly across Main and Branch 2 clinics.
- **Resilient Offline & Keyboard-Safe Root Shell:** `GetMaterialApp.builder` wraps screens in density-compensated `MediaQuery` → `SecurityGateWidget` → `NetworkBannerHost` (maintaining a constant `Column -> Expanded` ancestor invariant so banner toggles never unmount routes or dismiss the keyboard), while `OfflineSyncService` replays queued writes with exponential backoff.
- **Native Platform Security & Lifecycle Bridges (`com.macincode.wittedental/security`):**
  - **Android:** `FLAG_SECURE` screenshot/switcher masking, R8 obfuscation, keystore release guard, and borderless adaptive launcher icons (`mipmap-anydpi-v26`).
  - **iOS:** Full `UIScene` adoption (`SceneDelegate : FlutterSceneDelegate` + `AppDelegate : FlutterImplicitEngineDelegate` + `UIApplicationSceneManifest`) with a non-interactive app-switcher blur overlay (`privacyOverlay`) and 21 opaque `AppIcon` assets.
- **Environment-Based Configuration & Automated Verification:** `--dart-define=API_BASE_URL` overrides, Firebase Remote Config version gating, `ErrorWidget.builder` / `ApiServices.friendlyError` release safety, and `32` passing UI/navigation widget tests in `test/ui/`.
