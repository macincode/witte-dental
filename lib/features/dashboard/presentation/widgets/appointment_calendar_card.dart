import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/treatment_formatter.dart';
import '../../../shared/widgets/hospital_ui.dart';

/// Interactive monthly appointment calendar matching `witte-frontend`'s
/// `DashboardCalendar` component with date-click appointment breakdown.
class AppointmentCalendarCard extends StatefulWidget {
  const AppointmentCalendarCard({
    super.key,
    required this.appointmentsByDate,
    this.initialMonth,
    this.onMonthChanged,
    this.isLoading = false,
  });

  /// Map of normalized `'YYYY-MM-DD'` date string -> list of appointment maps
  /// for that date.
  final Map<String, List<Map<String, dynamic>>> appointmentsByDate;
  final DateTime? initialMonth;
  final ValueChanged<String>? onMonthChanged;
  final bool isLoading;

  @override
  State<AppointmentCalendarCard> createState() =>
      _AppointmentCalendarCardState();
}

class _AppointmentCalendarCardState extends State<AppointmentCalendarCard> {
  late DateTime _currentMonth;
  String? _selectedDateKey;

  @override
  void initState() {
    super.initState();
    final base = widget.initialMonth ?? DateTime.now();
    _currentMonth = DateTime(base.year, base.month);
    final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
    _selectedDateKey = todayKey;
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_currentMonth.year, _currentMonth.month + delta);
    setState(() {
      _currentMonth = next;
    });
    widget.onMonthChanged?.call(DateFormat('yyyy-MM').format(next));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month);
    final daysInMonth = DateUtils.getDaysInMonth(
      _currentMonth.year,
      _currentMonth.month,
    );
    // DateTime.weekday: 1=Mon..7=Sun -> Sun-first offset (0..6)
    final leadingEmpty = firstDay.weekday % 7;
    final totalCells = ((leadingEmpty + daysInMonth + 6) ~/ 7) * 7;
    final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final selectedAppointments = _selectedDateKey != null
        ? (widget.appointmentsByDate[_selectedDateKey] ?? const [])
        : const <Map<String, dynamic>>[];
    final isDark = theme.brightness == Brightness.dark;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : isDark
        ? AppTheme.darkThemeSurfaceColor
        : AppTheme.lightThemeSurfaceColor;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: isDark || pureDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.calendar_month_rounded,
                    color: scheme.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Appointment Calendar',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Previous Month',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _shiftMonth(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Text(
                  DateFormat('MMM yyyy').format(_currentMonth),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  tooltip: 'Next Month',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _shiftMonth(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                  .map(
                    (d) => Expanded(
                      child: Center(
                        child: Text(
                          d.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: Color(0xFF8C97A8),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            if (widget.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1,
                ),
                itemCount: totalCells,
                itemBuilder: (context, index) {
                  final dayNum = index - leadingEmpty + 1;
                  if (dayNum < 1 || dayNum > daysInMonth) {
                    return const SizedBox.shrink();
                  }

                  final dateKey =
                      '${_currentMonth.year}-${_currentMonth.month.toString().padLeft(2, '0')}-${dayNum.toString().padLeft(2, '0')}';
                  final dayAppts =
                      widget.appointmentsByDate[dateKey] ?? const [];
                  final hasAppts = dayAppts.isNotEmpty;
                  final isToday = dateKey == todayKey;
                  final isSelected = dateKey == _selectedDateKey;

                  final bgColor = isSelected
                      ? scheme.primary
                      : isToday
                      ? scheme.primary.withValues(alpha: 0.14)
                      : hasAppts
                      ? scheme.surfaceContainerHighest.withValues(alpha: 0.55)
                      : Colors.transparent;

                  final fgColor = isSelected
                      ? Colors.white
                      : isToday
                      ? scheme.primary
                      : scheme.onSurface;

                  return Material(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _selectedDateKey = dateKey),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Text(
                            '$dayNum',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected || isToday || hasAppts
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: fgColor,
                            ),
                          ),
                          if (hasAppts)
                            Positioned(
                              bottom: 4,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? Colors.white
                                          : scheme.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  if (dayAppts.length > 1) ...[
                                    const SizedBox(width: 2),
                                    Text(
                                      '${dayAppts.length}',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? Colors.white
                                            : scheme.primary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 14),
            Divider(height: 1, color: scheme.outlineVariant),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  _selectedDateKey == todayKey
                      ? "Today's Schedule"
                      : 'Visits on ${_selectedDateKey ?? ''}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${selectedAppointments.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (selectedAppointments.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'No appointments scheduled on this date.',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else
              ...selectedAppointments.take(6).map((apt) {
                final patient = _extractPatientName(apt);
                final doctor = formatDoctorName(
                  apt['doctor_name'] ??
                      '${apt['doctor_first_name'] ?? ''} ${apt['doctor_sur_name'] ?? ''}',
                );
                final treatment = formatTreatmentSummary(apt);
                final time = (apt['appointment_time'] ?? '').toString();
                final status =
                    (apt['appointment_status'] ?? apt['status'] ?? 'pending')
                        .toString();

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.4,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      dense: true,
                      onTap: () => HospitalDetailSheet.show(
                        context,
                        title: patient,
                        subtitle:
                            '$_selectedDateKey ${time.isNotEmpty ? '• $time' : ''}',
                        badge: status,
                        icon: Icons.event_available_rounded,
                        fields: [
                          HospitalDetailField(
                            label: 'Treatment',
                            value: treatment,
                            icon: Icons.medical_services_outlined,
                          ),
                          HospitalDetailField(
                            label: 'Doctor',
                            value: doctor,
                            icon: Icons.medical_information_outlined,
                          ),
                          HospitalDetailField(
                            label: 'Time',
                            value: time.isNotEmpty ? time : 'Scheduled',
                            icon: Icons.schedule_rounded,
                          ),
                        ],
                      ),
                      leading: CircleAvatar(
                        radius: 17,
                        backgroundColor: AppTheme.primaryColor.withValues(
                          alpha: 0.14,
                        ),
                        child: const Icon(
                          Icons.event_note_rounded,
                          size: 17,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      title: Text(
                        patient,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '$treatment • $doctor',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (time.isNotEmpty)
                            Text(
                              time,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          const SizedBox(height: 2),
                          HospitalStatusBadge(label: status),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  static String _extractPatientName(Map<String, dynamic> apt) {
    final full = (apt['patient_name'] ?? '').toString().trim();
    if (full.isNotEmpty) return full;
    final combined =
        '${apt['patient_first_name'] ?? apt['first_name'] ?? ''} ${apt['patient_surname'] ?? apt['surname'] ?? ''}'
            .trim();
    return combined.isNotEmpty ? combined : 'Patient';
  }
}

/// Normalizes either `calendar_data.appointments_by_date` or a raw `/appointment_list`
/// payload into a normalized `'YYYY-MM-DD'` keyed map of appointment maps.
Map<String, List<Map<String, dynamic>>> buildCalendarAppointmentsMap({
  List<dynamic>? rawAppointments,
  dynamic calendarDataRaw,
}) {
  final result = <String, List<Map<String, dynamic>>>{};

  if (rawAppointments != null) {
    for (final raw in rawAppointments) {
      if (raw is! Map) continue;
      final m = Map<String, dynamic>.from(raw);
      final rawDate = (m['appointment_date'] ?? m['date'] ?? '').toString();
      if (rawDate.length < 10) continue;
      final dateKey = rawDate.substring(0, 10);
      result.putIfAbsent(dateKey, () => <Map<String, dynamic>>[]).add(m);
    }
  }

  if (result.isEmpty && calendarDataRaw is List) {
    for (final raw in calendarDataRaw) {
      if (raw is! Map) continue;
      final m = Map<String, dynamic>.from(raw);
      final rawDate = (m['appointment_date'] ?? m['date'] ?? '').toString();
      if (rawDate.length < 10) continue;
      final dateKey = rawDate.substring(0, 10);
      final nested = m['appointments'];
      if (nested is List) {
        for (final a in nested.whereType<Map>()) {
          result
              .putIfAbsent(dateKey, () => <Map<String, dynamic>>[])
              .add(Map<String, dynamic>.from(a));
        }
      } else {
        result.putIfAbsent(dateKey, () => <Map<String, dynamic>>[]).add(m);
      }
    }
  }

  return result;
}
