class ApiEndpoints {
  // Base URL (overrideable via --dart-define=API_BASE_URL=...)
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://witteapp.macincode.com/api',
  );

  // Auth & App Config
  static const String appVersion = '/app-version';
  static const String currentUser = '/user';
  static const String enhancedLogin = '/enhanced/login';
  static const String checkPatientMobile = '/check_patient_mobile';
  static const String superAdminLogin = '/superadmin/login';
  static const String adminLogin = '/admin/login';
  static const String staffLogin = '/login';
  static const String saasLogin = '/saas/login';
  static const String logout = '/logout';

  // Dashboard & Analytics
  static const String superAdminDashboard = '/superadmin/dashboard';
  static const String adminDashboard = '/admin/dashboard';
  static const String dashboardHome = '/dashboard/home';
  static const String roleBasedDashboard = '/dashboard/role-based';
  static const String getCounts = '/counts';

  // Super Admin SaaS & Notifications
  static const String saasOverview = '/saas/overview';
  static const String saasBusinesses = '/saas/businesses';
  static const String saasAnalytics = '/saas/analytics';
  static const String toggleBusinessStatus =
      '/saas/business/{id}/toggle-status';
  static const String updateBusinessSubscription =
      '/saas/business/{id}/subscription';
  static const String adminNotifications = '/admin/notifications';
  static const String adminNotificationsUnread = '/admin/notifications/unread';
  static const String markAdminNotificationRead =
      '/admin/notifications/{id}/read';
  static const String markAllAdminNotificationsRead =
      '/admin/notifications/read-all';

  // Doctor Management & Schedule
  static const String getDoctorList = '/doctor_list';
  static const String storeDoctor = '/store_doctor';
  static const String updateDoctor = '/update_doctor';
  static const String deleteDoctor = '/delete_doctor';
  static const String getDoctorDepartments = '/doctor_departments';
  static const String addDoctorDepartment = '/doctor_department_add';
  static const String doctorAppointments = '/doctor_appointments';
  static const String overallDoctorAppointments =
      '/overall_doctor_appointments';
  static const String doctorEarning = '/doctor_earning';
  static const String doctorSchedule = '/doctor/{id}/schedule';

  // Patient Management & Global Patients
  static const String getPatientList = '/patient_list';
  static const String newPatientList = '/new_patient_list';
  static const String oldPatientList = '/old_patient_list';
  static const String storePatient = '/store_patient';
  static const String updatePatient = '/update_patient';
  static const String deletePatient = '/delete_patient';
  static const String registerPatientToBranch = '/register_patient_to_branch';
  static const String globalPatientSearch = '/global-patients/search';
  static const String globalPatientRegister = '/global-patients/register';
  static const String globalPatientList = '/global-patients/list';
  static const String searchByGlobalPatientId = '/search_by_global_patient_id';
  static const String patientByGlobalId = '/patient/global/{id}';
  static const String checkPatientBranchAccess = '/check_patient_branch_access';
  static const String crossBranchPatientData = '/cross_branch_patient_data';
  static const String getPatientMemberId = '/global-patients/member-id';
  static const String generateAiSummary = '/generate_ai_summary';
  static const String patientInfo = '/patient_info';

  // Staff Management
  static const String getStaffList = '/staff_list';
  static const String storeStaff = '/store_staff';
  static const String updateStaff = '/update_staff';
  static const String deleteStaff = '/delete_staff';
  static const String getStaffCategories = '/staff_category_list';
  static const String storeStaffCategory = '/store_staff_category';
  static const String updateStaffCategory = '/update_staff_category';
  static const String deleteStaffCategory = '/delete_staff_category';

  // Profiles & Password Management
  static const String adminProfile = '/admin_profile';
  static const String doctorProfile = '/doctor_profile';
  static const String staffProfile = '/staff_profile';
  static const String patientProfile = '/patient_profile';
  static const String doctorChangePassword = '/doctor_change_password';
  static const String staffChangePassword = '/staff_change_password';
  static const String patientChangePassword = '/patient_change_password';

  // Appointment Management & Delay Tracking
  static const String getAppointmentList = '/appointment_list';
  static const String appointmentListV2 = '/appointment_list_v2';
  static const String storeAppointment = '/store_appointment';
  static const String updateAppointments = '/update_appointments';
  static const String deleteAppointment = '/delete_appointments';
  static const String appointmentStatusUpdate = '/appointment_status_update';
  static const String rescheduleAppointment = '/reschedule_appointment';
  static const String getUpcomingAppointments = '/upcoming_appointments';
  static const String upcomingAppointmentsV2 = '/upcoming_appointments_v2';
  static const String getAppointmentsByDate = '/appointment_custom_date';
  static const String addAppointmentSummary = '/appointment_summary';
  static const String patientAppointment = '/patient_appointment';
  static const String patientAppointmentList = '/patient_appointment_list';
  static const String appointmentDelayStats = '/appointment-delays/stats';
  static const String appointmentMarkStarted =
      '/appointment-delays/mark-started';
  static const String appointmentCheckDelays =
      '/appointment-delays/check-delays';

  // Pharmacy Management (synchronized with web prescription_subcategory)
  static const String getPharmacyList = '/prescriptionsubCategoryList';
  static const String storePharmacyItem = '/storetprescriptionsubCategory';
  static const String updatePharmacyItem = '/updatetprescriptionsubCategory';
  static const String deletePharmacyItem = '/deletetprescriptionsubCategory';
  static const String getPharmacyCategories = '/pharmacy_category_list';
  static const String storePharmacyCategory = '/store_pharmacy_category';

  // Inventory Management
  static const String getInventoryList = '/inventory_list';
  static const String storeInventoryItem = '/store_inventory';
  static const String updateInventoryItem = '/update_inventory';
  static const String deleteInventoryItem = '/delete_inventory';
  static const String getInventoryCategories = '/inventory_category_list';
  static const String storeInventoryCategory = '/store_inventory_category';

  // Accounts, Prescriptions & Financial Management
  static const String getAccountsList = '/accountslist';
  static const String accountsSummaryByRange = '/accounts_summary_by_range';
  static const String listMembershipAccount = '/list_membership_account';
  static const String storePharmacyAccountEntry = '/store_pharmacy_account';
  static const String storeInventoryAccountEntry = '/store_inventory_account';
  static const String storeLabAccountEntry = '/store_lab_account';
  static const String getStaffSalary = '/get_staff_salary';
  static const String storeStaffSalary = '/store_staff_salary';
  static const String storeDoctorSalary = '/store_doctor_salary';
  static const String listSalaries = '/list_salaries';
  static const String doctorConsultantDetails = '/doctor_consultant_details';
  static const String paymentList = '/payment_list';
  static const String listPaymentTrans = '/list_payment_trans';
  static const String patientPaymentHistory = '/patient-payments/history/{id}';
  static const String patientPaymentConfig = '/patient-payments/config';
  static const String createPatientPaymentOrder =
      '/patient-payments/create-order';
  static const String verifyPatientPayment = '/patient-payments/verify';
  static const String getPaymentSettingsByHospital =
      '/hospital/settings/payment/{id}';
  static const String patientPrescriptionList = '/patient_prescription_list';
  static const String patientPrescriptionListMapping =
      '/patient_prescription_list_mapping';

  // SaaS & Business / Hospital Management
  static const String getSaasPlans = '/saas-plans';
  static const String createSaasPlan = '/saas-plans';
  static const String getBusinessProfile = '/business/profile';
  static const String updateBusinessProfile = '/business/profile';
  static const String uploadBusinessLogo = '/business/logo';
  static const String userBusinesses = '/user/businesses';
  static const String switchBusiness = '/business/{id}/switch';
  static const String getAvailableHospitals = '/hospitals/available';
  static const String switchHospitalContext = '/hospital/switch';
  static const String getHospitalProfile = '/hospital/profile';

  // Hospital Settings
  static const String getHospitalSettings = '/hospital/settings';
  static const String updatePaymentSettings = '/hospital/settings/payment';
  static const String updateWhatsappSettings = '/hospital/settings/whatsapp';
  static const String updateNotificationSettings =
      '/hospital/settings/notifications';
  static const String updateAiSettings = '/hospital/settings/ai-settings';
  static const String testWhatsappConnection =
      '/hospital/settings/test-whatsapp';

  // Treatment & Mapping
  static const String treatmentPlanMappingList = '/treatment_plan_mapping_list';
  static const String storeTreatmentPlanMapping =
      '/store_treatment_plan_mapping';
  static const String updateTreatmentPlanMapping =
      '/update_treatment_plan_mapping';
  static const String deleteTreatmentPlanMapping =
      '/delete_treatment_plan_mapping';
  static const String diagnosisList = '/diagnosisList';
  static const String diagnosisTypeList = '/diagnosistypeList';
  static const String treatmentPlanList = '/treatmentList';
  static const String treatmentProcedureList = '/treatmentProcedureList';
  static const String storePaymentTrans = '/store_payment_trans';
  static const String updatePaymentTrans = '/update_payment_trans';
  static const String storePrescriptionPay = '/store_prescription_Payments';

  // Notifications & Enquiries
  static const String getNotifications = '/get_notificationsList';
  static const String changeNotificationStatus = '/change_notification_status';
  static const String notifications = '/notifications';
  static const String markAllNotificationsRead = '/notifications/read-all';
  static const String markNotificationRead = '/notifications/{id}/read';
  static const String storeEnquiry = '/store_enquiry';
  static const String getEnquiryList = '/get_enquiry_list';
  static const String updateEnquiryStatus = '/update_enquiry_status';
  static const String deleteEnquiry = '/delete_enquiry';

  // DICOM & Medical Imaging
  static const String uploadDicomFile = '/dicom/upload';
  static const String getPatientDicomFiles = '/dicom/patient/{id}/files';
  static const String getDicomFileDetails = '/dicom/file/{id}';
  static const String getDicomFileImage = '/dicom/file/{id}/image';
  static const String getDicomFileThumbnail = '/dicom/file/{id}/thumbnail';
  static const String downloadDicomFile = '/dicom/file/{id}/download';
  static const String saveDicomAnnotations = '/dicom/annotations';

  // Clinical Operations (Lab Cases, Sterilization Logs, Audit Logs)
  static const String clinicalOpsBase = '/clinical-ops';
  static const String clinicalOpsLabCases = '/clinical-ops/lab_cases';
  static const String clinicalOpsSterilizationLogs =
      '/clinical-ops/sterilization_logs';
  static const String clinicalOpsAuditLogs = '/clinical-ops/audit_logs';

  // Treatment & Medical Records
  static const String getTreatmentList = '/treatment_list';
  static const String getCategories = '/category_list';
  static const String storeCategory = '/store_category';
  static const String getTreatmentMethods = '/treatmentmethodList';
  static const String storeTreatmentMethod = '/storetreatmentmethod';
  static const String getMedicalRecords = '/medical_record_list';
  static const String storeMedicalRecord = '/store_medical_record';
  static const String getMedicalCategories = '/medicalCategoryList';
  static const String getPatientMedicalReport = '/getPatientMedicalReport';
  static const String savePatientMedicalReport = '/savePatientMedicalReport';
  static const String deletePatientMedicalReport =
      '/deletePatientMedicalReport';

  // Push Device Tokens & Self-Service Account Deletion
  static const String deviceTokens = '/device-tokens';
  static const String notificationPreferences = '/notifications/preferences';
  static const String deleteAccount = '/account/delete';

  // Phase 1A & 1B Clinical Safety, Queue, Consents, Notes, Estimates, Insurance/EMI & 2FA
  static const String roleTimelineHistory = '/timeline_history';
  static const String patientClinicalAlerts = '/patient_clinical_alerts';
  static const String storePatientAlert = '/store_patient_alert';
  static const String resolvePatientAlert = '/resolve_patient_alert';
  static const String clinicOperatories = '/clinic_operatories';
  static const String queueBoard = '/queue_board';
  static const String updateQueueStage = '/update_queue_stage';
  static const String queueReorder = '/queue_reorder';
  static const String messageThreads = '/messages/threads';
  static const String messageThread = '/messages/thread/{id}';
  static const String messageSend = '/messages/send';
  static const String clinicalAiExtractComplaint =
      '/clinical-ai/extract-complaint';
  static const String clinicalAiDifferentialDx =
      '/clinical-ai/differential-diagnosis';
  static const String clinicalAiPostOpTemplates =
      '/clinical-ai/post-op-templates';
  static const String labCaseSketchAwb = '/lab-cases/{id}/sketch-awb';
  static const String bookingDepositsPolicy = '/booking-deposits/policy';
  static const String bookingDepositsAppointment =
      '/booking-deposits/appointments/{id}';
  static const String consentTemplates = '/consent_templates';
  static const String patientConsents = '/patient_consents';
  static const String signPatientConsent = '/sign_patient_consent';
  static const String patientClinicalNotes = '/patient_clinical_notes';
  static const String signClinicalNote = '/sign_clinical_note';
  static const String addClinicalNoteAddendum = '/add_clinical_note_addendum';
  static const String treatmentEstimates = '/treatment_estimates';
  static const String publicEstimate = '/public/estimate';
  static const String insuranceEmiOverview = '/insurance_emi_overview';
  static const String payEmiInstallment = '/pay_emi_installment';
  static const String localizationSettings = '/localization_settings';
  static const String securitySettings = '/security_settings';
  static const String security2faSetup = '/security_2fa_setup';
  static const String security2faVerify = '/security_2fa_verify';
  static const String security2faDisable = '/security_2fa_disable';
  static const String securityRevokeSession = '/security_revoke_session';

  // Phase 2 Enterprise Dental Chain (CH-01, CH-02, CH-05, CH-06, CH-07, CH-09, CH-10)
  static const String referralsMeta = '/referrals/meta';
  static const String referrals = '/referrals';
  static const String doctorCredentials = '/doctors/credentials';
  static const String hqCommandOverview = '/hq-command/overview';
  static const String supplyChainOverview = '/supply-chain/overview';
  static const String supplyChainWarehouses = '/supply-chain/warehouses';
  static const String supplyChainBatches = '/supply-chain/batches';
  static const String supplyChainDispense =
      '/supply-chain/batches/dispense-fefo';
  static const String supplyChainRequisitions = '/supply-chain/requisitions';
  static const String labPartners = '/lab-portal/partners';
  static const String labCasesAttachments = '/lab-portal/cases';
  static const String labPortalAttachments = '/lab-portal/attachments';
  static const String membershipPlans = '/membership-plans';
  static const String memberships = '/memberships';
  static const String membershipsAll = '/memberships/all';
  static const String membershipsAssign = '/memberships/assign';
  static const String membershipsStats = '/memberships/stats';
  static const String loyaltyWallet = '/loyalty/wallet';
  static const String loyaltyAdjust = '/loyalty/transactions';
  static const String loyaltyReceiptVault = '/loyalty/receipt-vault';
  static const String checkoutPatientBenefits = '/checkout/patient-benefits';
  static const String codingFeeBooks = '/coding-fee-books';
  static const String teleDentistry = '/tele-dentistry';
  static const String waitlist = '/waitlist';
  static const String specialtyClinical = '/specialty-clinical';
  static const String flyingRoster = '/flying-roster';
  static const String refills = '/refills';

  // AI Clinical Co-Pilot & Witte Scanner
  static const String copilotCommands = '/copilot/commands';
  static const String copilotSessions = '/copilot/sessions';
  static const String copilotChat = '/copilot/chat';
  static const String copilotAiSettings = '/copilot/ai-settings';
  static const String scannerScan = '/scanner/scan';
  static const String scannerAct = '/scanner/act';

  // Global Competitor Gap Closure APIs
  static const String imagingTwainIngest = '/imaging/twain-ingest';
  static const String statutoryClearinghouseConfig =
      '/statutory-edi/clearinghouse-config';
  static const String statutoryVerify270 = '/statutory-edi/verify-270';
  static const String statutoryEra835 = '/statutory-edi/era-835';
  static const String voipCall = '/voip/call';
  static const String voipOutbound = '/voip/outbound';
  static const String voipTwilioSettings = '/voip/twilio-settings';
  static const String voipScreenPops = '/voip/screen-pops';
  static const String voipAttribution = '/voip/attribution';
}
