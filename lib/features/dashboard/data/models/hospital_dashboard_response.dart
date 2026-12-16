Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

List<dynamic> _asList(dynamic value) {
  if (value is List) return value;
  if (value is Map) return value.values.toList();
  return <dynamic>[];
}

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

double _asDouble(dynamic value, [double fallback = 0.0]) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

class HospitalDashboardResponse {
  HospitalDashboardResponse({
    required this.status,
    required this.message,
    required this.data,
  });

  factory HospitalDashboardResponse.fromJson(Map<String, dynamic> json) {
    return HospitalDashboardResponse(
      status: json['status'] == true,
      message: json['message']?.toString() ?? '',
      data: HospitalDashboardData.fromJson(_asMap(json['data'])),
    );
  }
  final bool status;
  final String message;
  final HospitalDashboardData data;
}

class HospitalDashboardData {
  HospitalDashboardData({
    required this.hospitalId,
    required this.stats,
    required this.todayAppointments,
    required this.upcomingAppointments,
    required this.recentActivities,
    required this.calendarData,
    required this.revenueChart,
    required this.quickStats,
    required this.topTreatments,
    required this.doctorPerformance,
    required this.patientRetention,
    required this.paymentStats,
    required this.peakHours,
    required this.delayStats,
    required this.enterprisePulse,
    required this.meta,
  });

  factory HospitalDashboardData.fromJson(Map<String, dynamic> json) {
    return HospitalDashboardData(
      hospitalId: json['hospital_id']?.toString() ?? '',
      stats: HospitalStats.fromJson(_asMap(json['stats'])),
      todayAppointments: _asList(json['today_appointments']),
      upcomingAppointments: _asList(json['upcoming_appointments']),
      recentActivities: _asList(json['recent_activities'])
          .map((e) => RecentActivity.fromJson(_asMap(e)))
          .toList(),
      calendarData: CalendarData.fromJson(_asMap(json['calendar_data'])),
      revenueChart: RevenueChart.fromJson(_asMap(json['revenue_chart'])),
      quickStats: QuickStats.fromJson(_asMap(json['quick_stats'])),
      topTreatments: _asList(json['top_treatments'])
          .map((e) => TopTreatment.fromJson(_asMap(e)))
          .toList(),
      doctorPerformance: _asList(json['doctor_performance'])
          .map((e) => DoctorPerformance.fromJson(_asMap(e)))
          .toList(),
      patientRetention: PatientRetention.fromJson(
        _asMap(json['patient_retention']),
      ),
      paymentStats: PaymentStats.fromJson(_asMap(json['payment_stats'])),
      peakHours: _asList(json['peak_hours'])
          .map((e) => PeakHour.fromJson(_asMap(e)))
          .toList(),
      delayStats: DelayStats.fromJson(_asMap(json['delay_stats'])),
      enterprisePulse: EnterprisePulse.fromJson(
        _asMap(json['enterprise_pulse']),
      ),
      meta: Meta.fromJson(_asMap(json['meta'])),
    );
  }
  final String hospitalId;
  final HospitalStats stats;
  final List<dynamic> todayAppointments;
  final List<dynamic> upcomingAppointments;
  final List<RecentActivity> recentActivities;
  final CalendarData calendarData;
  final RevenueChart revenueChart;
  final QuickStats quickStats;
  final List<TopTreatment> topTreatments;
  final List<DoctorPerformance> doctorPerformance;
  final PatientRetention patientRetention;
  final PaymentStats paymentStats;
  final List<PeakHour> peakHours;
  final DelayStats delayStats;
  final EnterprisePulse enterprisePulse;
  final Meta meta;
}

class HospitalStats {
  HospitalStats({
    required this.totalPatients,
    required this.todayAppointments,
    required this.monthlyRevenue,
    required this.monthlyAppointments,
    required this.activeStaff,
    required this.pendingAppointments,
    required this.completedTreatments,
    required this.lifetimePatients,
    required this.lifetimeAppointments,
    required this.lifetimeRevenue,
    required this.trends,
  });

  factory HospitalStats.fromJson(Map<String, dynamic> json) {
    return HospitalStats(
      totalPatients: _asInt(json['total_patients']),
      todayAppointments: _asInt(json['today_appointments']),
      monthlyRevenue: _asDouble(json['monthly_revenue']),
      monthlyAppointments: _asInt(json['monthly_appointments']),
      activeStaff: _asInt(json['active_staff']),
      pendingAppointments: _asInt(json['pending_appointments']),
      completedTreatments: _asInt(json['completed_treatments']),
      lifetimePatients: _asInt(json['lifetime_patients']),
      lifetimeAppointments: _asInt(json['lifetime_appointments']),
      lifetimeRevenue: _asDouble(json['lifetime_revenue']),
      trends: Trends.fromJson(_asMap(json['trends'])),
    );
  }
  final int totalPatients;
  final int todayAppointments;
  final double monthlyRevenue;
  final int monthlyAppointments;
  final int activeStaff;
  final int pendingAppointments;
  final int completedTreatments;
  final int lifetimePatients;
  final int lifetimeAppointments;
  final double lifetimeRevenue;
  final Trends trends;
}

class Trends {
  Trends({
    required this.patients,
    required this.appointments,
    required this.revenue,
  });

  factory Trends.fromJson(Map<String, dynamic> json) {
    return Trends(
      patients: TrendData.fromJson(_asMap(json['patients'])),
      appointments: TrendData.fromJson(_asMap(json['appointments'])),
      revenue: TrendData.fromJson(_asMap(json['revenue'])),
    );
  }
  final TrendData patients;
  final TrendData appointments;
  final TrendData revenue;
}

class TrendData {
  TrendData({required this.value, required this.direction});

  factory TrendData.fromJson(Map<String, dynamic> json) {
    return TrendData(
      value: _asInt(json['value']),
      direction: json['direction']?.toString() ?? 'up',
    );
  }
  final int value;
  final String direction;
}

class RecentActivity {
  RecentActivity({
    required this.type,
    required this.message,
    required this.time,
    required this.icon,
  });

  factory RecentActivity.fromJson(Map<String, dynamic> json) {
    return RecentActivity(
      type: json['type']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      time: json['time']?.toString() ?? '',
      icon: json['icon']?.toString() ?? '',
    );
  }
  final String type;
  final String message;
  final String time;
  final String icon;
}

class CalendarData {
  CalendarData({required this.currentMonth, required this.appointmentsByDate});

  factory CalendarData.fromJson(Map<String, dynamic> json) {
    return CalendarData(
      currentMonth: json['current_month']?.toString() ?? '',
      appointmentsByDate: _asList(json['appointments_by_date']),
    );
  }
  final String currentMonth;
  final List<dynamic> appointmentsByDate;
}

class RevenueChart {
  RevenueChart({
    required this.monthlyData,
    required this.totalRevenue,
    required this.growthPercentage,
  });

  factory RevenueChart.fromJson(Map<String, dynamic> json) {
    return RevenueChart(
      monthlyData: _asList(json['monthly_data'])
          .map((e) => MonthlyData.fromJson(_asMap(e)))
          .toList(),
      totalRevenue: _asDouble(json['total_revenue']),
      growthPercentage: _asDouble(json['growth_percentage']),
    );
  }
  final List<MonthlyData> monthlyData;
  final double totalRevenue;
  final double growthPercentage;
}

class MonthlyData {
  MonthlyData({
    required this.month,
    required this.revenue,
    required this.appointments,
  });

  factory MonthlyData.fromJson(Map<String, dynamic> json) {
    return MonthlyData(
      month: json['month']?.toString() ?? '',
      revenue: _asDouble(json['revenue']),
      appointments: _asInt(json['appointments']),
    );
  }
  final String month;
  final double revenue;
  final int appointments;
}

class QuickStats {
  QuickStats({
    required this.patientDemographics,
    required this.popularTreatments,
  });

  factory QuickStats.fromJson(Map<String, dynamic> json) {
    return QuickStats(
      patientDemographics: PatientDemographics.fromJson(
        _asMap(json['patient_demographics']),
      ),
      popularTreatments: _asList(json['popular_treatments'])
          .map((e) => PopularTreatment.fromJson(_asMap(e)))
          .toList(),
    );
  }
  final PatientDemographics patientDemographics;
  final List<PopularTreatment> popularTreatments;
}

class PatientDemographics {
  PatientDemographics({
    required this.ageGroups,
    required this.genderDistribution,
  });

  factory PatientDemographics.fromJson(Map<String, dynamic> json) {
    return PatientDemographics(
      ageGroups: _asList(json['age_groups'])
          .map((e) => AgeGroup.fromJson(_asMap(e)))
          .toList(),
      genderDistribution: GenderDistribution.fromJson(
        _asMap(json['gender_distribution']),
      ),
    );
  }
  final List<AgeGroup> ageGroups;
  final GenderDistribution genderDistribution;
}

class GenderDistribution {
  GenderDistribution({required this.male, required this.female});

  factory GenderDistribution.fromJson(Map<String, dynamic> json) {
    return GenderDistribution(
      male: GenderData.fromJson(_asMap(json['male'])),
      female: GenderData.fromJson(_asMap(json['female'])),
    );
  }
  final GenderData male;
  final GenderData female;
}

class GenderData {
  GenderData({required this.count, required this.percentage});

  factory GenderData.fromJson(Map<String, dynamic> json) {
    return GenderData(
      count: _asInt(json['count']),
      percentage: _asDouble(json['percentage']),
    );
  }
  final int count;
  final double percentage;
}

class PatientRetention {
  PatientRetention({
    required this.newPatientsThisMonth,
    required this.returningPatients,
    required this.retentionRate,
  });

  factory PatientRetention.fromJson(Map<String, dynamic> json) {
    return PatientRetention(
      newPatientsThisMonth: _asInt(json['new_patients_this_month']),
      returningPatients: _asInt(json['returning_patients']),
      retentionRate: _asDouble(json['retention_rate']),
    );
  }
  final int newPatientsThisMonth;
  final int returningPatients;
  final double retentionRate;
}

class PaymentStats {
  PaymentStats({
    required this.collectedThisMonth,
    required this.pendingPayments,
    required this.collectionRate,
  });

  factory PaymentStats.fromJson(Map<String, dynamic> json) {
    return PaymentStats(
      collectedThisMonth: _asDouble(json['collected_this_month']),
      pendingPayments: _asDouble(json['pending_payments']),
      collectionRate: _asDouble(json['collection_rate']),
    );
  }
  final double collectedThisMonth;
  final double pendingPayments;
  final double collectionRate;
}

class AgeGroup {
  AgeGroup({
    required this.range,
    required this.count,
    required this.percentage,
  });

  factory AgeGroup.fromJson(Map<String, dynamic> json) {
    return AgeGroup(
      range: json['range']?.toString() ?? '',
      count: _asInt(json['count']),
      percentage: _asDouble(json['percentage']),
    );
  }
  final String range;
  final int count;
  final double percentage;
}

class PopularTreatment {
  PopularTreatment({
    required this.name,
    required this.count,
    required this.percentage,
  });

  factory PopularTreatment.fromJson(Map<String, dynamic> json) {
    return PopularTreatment(
      name: json['name']?.toString() ?? '',
      count: _asInt(json['count']),
      percentage: _asDouble(json['percentage']),
    );
  }
  final String name;
  final int count;
  final double percentage;
}

class TopTreatment {
  TopTreatment({
    required this.name,
    required this.count,
    required this.revenue,
  });

  factory TopTreatment.fromJson(Map<String, dynamic> json) {
    return TopTreatment(
      name: json['name']?.toString() ?? '',
      count: _asInt(json['count']),
      revenue: _asDouble(json['revenue']),
    );
  }
  final String name;
  final int count;
  final double revenue;
}

class DoctorPerformance {
  DoctorPerformance({
    required this.name,
    required this.patientsTreated,
    required this.revenue,
    required this.rating,
  });

  factory DoctorPerformance.fromJson(Map<String, dynamic> json) {
    return DoctorPerformance(
      name: json['name']?.toString() ?? '',
      patientsTreated: _asInt(json['patients_treated']),
      revenue: _asDouble(json['revenue']),
      rating: _asDouble(json['rating']),
    );
  }
  final String name;
  final int patientsTreated;
  final double revenue;
  final double rating;
}

class PeakHour {
  PeakHour({required this.time, required this.appointments});

  factory PeakHour.fromJson(Map<String, dynamic> json) {
    return PeakHour(
      time: json['time']?.toString() ?? '',
      appointments: _asInt(json['appointments']),
    );
  }
  final String time;
  final int appointments;
}

class DelayStats {
  DelayStats({
    required this.totalAppointments,
    required this.delayedAppointments,
    required this.avgDelayMinutes,
    required this.onTimePercentage,
  });

  factory DelayStats.fromJson(Map<String, dynamic> json) {
    return DelayStats(
      totalAppointments: _asInt(json['total_appointments']),
      delayedAppointments: _asInt(json['delayed_appointments']),
      avgDelayMinutes: _asInt(json['avg_delay_minutes']),
      onTimePercentage: _asInt(json['on_time_percentage'], 100),
    );
  }
  final int totalAppointments;
  final int delayedAppointments;
  final int avgDelayMinutes;
  final int onTimePercentage;
}

class Meta {
  Meta({
    required this.lastUpdated,
    required this.refreshInterval,
    required this.timezone,
  });

  factory Meta.fromJson(Map<String, dynamic> json) {
    return Meta(
      lastUpdated: json['last_updated']?.toString() ?? '',
      refreshInterval: _asInt(json['refresh_interval'], 300),
      timezone: json['timezone']?.toString() ?? 'UTC',
    );
  }
  final String lastUpdated;
  final int refreshInterval;
  final String timezone;
}

class EnterprisePulse {
  EnterprisePulse({
    required this.clinicRevenueMonth,
    required this.pharmacyRevenueMonth,
    required this.membershipRevenueMonth,
    required this.emiRevenueMonth,
    required this.activeMemberships,
    required this.membershipRevenueLifetime,
    required this.expiringMemberships30d,
    required this.walletCreditLiability,
    required this.pendingRefills,
    required this.chairsideWaiting,
    required this.chairsideSeated,
    required this.kioskCheckinsToday,
    required this.waitlistWaiting,
    required this.teleToday,
    required this.postOpRedFlags,
    required this.referralsPending,
    required this.crmActiveLeads,
    required this.crmOverdueSla,
    required this.npsScore,
    required this.npsOpenTickets,
    required this.cashShiftStatus,
    required this.expectedDrawerCash,
    required this.otToday,
    required this.biomedicalDueSoon,
    required this.fefoExpiring30d,
  });

  factory EnterprisePulse.fromJson(Map<String, dynamic> json) {
    final rev = _asMap(json['revenue_mix']);
    final mem = _asMap(json['membership_summary']);
    final loy = _asMap(json['loyalty_summary']);
    final ops = _asMap(json['ops_pulse']);
    final growth = _asMap(json['growth_cx']);
    final comp = _asMap(json['compliance_finance']);

    return EnterprisePulse(
      clinicRevenueMonth: _asDouble(rev['clinic']),
      pharmacyRevenueMonth: _asDouble(rev['pharmacy']),
      membershipRevenueMonth: _asDouble(rev['membership']),
      emiRevenueMonth: _asDouble(rev['emi']),
      activeMemberships: _asInt(mem['active_memberships']),
      membershipRevenueLifetime: _asDouble(mem['membership_revenue_lifetime']),
      expiringMemberships30d: _asInt(mem['expiring_soon_30d']),
      walletCreditLiability: _asDouble(loy['wallet_credit_liability']),
      pendingRefills: _asInt(loy['pending_refill_requests']),
      chairsideWaiting: _asInt(ops['chairside_waiting']),
      chairsideSeated: _asInt(ops['chairside_in_chair']),
      kioskCheckinsToday: _asInt(ops['kiosk_checkins_today']),
      waitlistWaiting: _asInt(ops['waitlist_waiting']),
      teleToday: _asInt(ops['tele_scheduled_today']),
      postOpRedFlags: _asInt(ops['post_op_red_flags']),
      referralsPending: _asInt(ops['referrals_pending']),
      crmActiveLeads: _asInt(growth['crm_active_leads']),
      crmOverdueSla: _asInt(growth['crm_overdue_sla']),
      npsScore: _asInt(growth['nps_score']),
      npsOpenTickets: _asInt(growth['nps_open_tickets']),
      cashShiftStatus: (comp['cash_shift_status'] ?? 'unopened').toString(),
      expectedDrawerCash: _asDouble(comp['expected_drawer_cash']),
      otToday: _asInt(comp['ot_scheduled_today']),
      biomedicalDueSoon: _asInt(comp['biomedical_due_soon']),
      fefoExpiring30d: _asInt(comp['fefo_expiring_30d']),
    );
  }

  final double clinicRevenueMonth;
  final double pharmacyRevenueMonth;
  final double membershipRevenueMonth;
  final double emiRevenueMonth;
  final int activeMemberships;
  final double membershipRevenueLifetime;
  final int expiringMemberships30d;
  final double walletCreditLiability;
  final int pendingRefills;
  final int chairsideWaiting;
  final int chairsideSeated;
  final int kioskCheckinsToday;
  final int waitlistWaiting;
  final int teleToday;
  final int postOpRedFlags;
  final int referralsPending;
  final int crmActiveLeads;
  final int crmOverdueSla;
  final int npsScore;
  final int npsOpenTickets;
  final String cashShiftStatus;
  final double expectedDrawerCash;
  final int otToday;
  final int biomedicalDueSoon;
  final int fefoExpiring30d;
}
