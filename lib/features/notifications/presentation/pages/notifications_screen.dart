import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  String _filter = 'All';
  List<Map<String, dynamic>> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  String _roleSlug() {
    final user = _auth.currentUser;
    if (user == null) return 'patient';
    return _auth.getRoleFromRoleId(user.roleId);
  }

  int _targetId() {
    final user = _auth.currentUser;
    if (_auth.isPatient) {
      final selectedId = int.tryParse('${_auth.selectedMember?['id'] ?? ''}');
      if (selectedId != null && selectedId > 0) return selectedId;
    }
    return user?.id ?? 0;
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await _api.post(
        ApiEndpoints.getNotifications,
        data: {'role': _roleSlug(), 'id': _targetId()},
      );
      final body = response.data;
      var raw = <dynamic>[];
      if (body is List) {
        raw = body;
      } else if (body is Map) {
        final nested = body['notifications'] ?? body['data'];
        if (nested is List) {
          raw = nested;
        } else if (nested is Map && nested['data'] is List) {
          raw = nested['data'] as List;
        }
      }
      if (mounted) {
        setState(() {
          _notifications = raw
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Unable to load notifications: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _isUnread(Map<String, dynamic> item) {
    final readFlag = item['is_read'];
    if (readFlag is bool) return !readFlag;
    if (readFlag is num) return readFlag == 0;
    final status = (item['status'] ?? item['${_roleSlug()}_status'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    if (status == 'waiting' || status == 'unread' || status == 'new') {
      return true;
    }
    return item['read_at'] == null && status.isEmpty;
  }

  Future<void> _markAsRead(Map<String, dynamic> item) async {
    if (!_isUnread(item)) return;
    final notifId = item['notification_id'] ?? item['id'];
    if (notifId == null) return;
    try {
      await _api.post(
        ApiEndpoints.changeNotificationStatus,
        data: {
          'role': _roleSlug(),
          'id': _targetId(),
          'notification_id': notifId,
        },
      );
      if (mounted) {
        setState(() {
          item['is_read'] = true;
          item['read_at'] = DateTime.now().toIso8601String();
          item['status'] = 'read';
        });
      }
    } catch (_) {}
  }

  void _openDetail(Map<String, dynamic> item) {
    unawaited(_markAsRead(item));
    final title = (item['title'] ?? item['subject'] ?? 'Clinical Alert')
        .toString()
        .trim();
    final message =
        (item['message'] ?? item['body'] ?? item['description'] ?? '-')
            .toString()
            .trim();
    final rawDate =
        (item['created_at'] ?? item['date'] ?? item['sent_at'] ?? '')
            .toString()
            .trim();
    final parsed = DateTime.tryParse(rawDate);
    final dateText = parsed != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(parsed)
        : (rawDate.isNotEmpty ? rawDate : '-');

    HospitalDetailSheet.show(
      context,
      title: title.isNotEmpty ? title : 'Clinical Alert',
      subtitle: dateText,
      icon: Icons.notifications_active_outlined,
      fields: [
        HospitalDetailField(
          label: 'Message',
          value: message.isNotEmpty ? message : '-',
          icon: Icons.notes_rounded,
        ),
        HospitalDetailField(
          label: 'Status',
          value: _isUnread(item) ? 'Unread' : 'Read',
          icon: Icons.mark_email_read_outlined,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final chipBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.65);

    final activeBranch = (_auth.currentHospital?['name'] ?? '')
        .toString()
        .trim();
    final unreadCount = _notifications.where(_isUnread).length;
    final filtered = _filter == 'Unread'
        ? _notifications.where(_isUnread).toList()
        : _notifications;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: ThemeAwareAppBar(
        title: 'Notifications',
        subtitle: activeBranch.isNotEmpty ? activeBranch : 'Inbox & Alerts',
        showDrawerLogo: true,
      ),
      body: RefreshIndicator(
        color: scheme.primary,
        onRefresh: _loadNotifications,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            Row(
              children: ['All', 'Unread'].map((label) {
                final selected = _filter == label;
                final count = label == 'Unread'
                    ? unreadCount
                    : _notifications.length;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    selected: selected,
                    showCheckmark: false,
                    backgroundColor: chipBg,
                    selectedColor: scheme.primary.withValues(alpha: 0.14),
                    side: BorderSide(
                      color: selected
                          ? scheme.primary.withValues(alpha: 0.45)
                          : borderColor,
                    ),
                    labelStyle: TextStyle(
                      color: selected ? scheme.primary : scheme.onSurface,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      fontSize: 12.5,
                    ),
                    label: Text('$label ($count)'),
                    onSelected: (_) {
                      HapticUtils.selection();
                      setState(() => _filter = label);
                    },
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    Text(
                      _error!,
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonal(
                      onPressed: _loadNotifications,
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              )
            else if (filtered.isEmpty)
              HospitalEmptyState(
                icon: Icons.notifications_none_rounded,
                title: _filter == 'Unread'
                    ? 'All caught up'
                    : 'No notifications yet',
                subtitle: _filter == 'Unread'
                    ? 'You have no unread clinical or billing alerts.'
                    : 'Appointment reminders, receipts, and clinic alerts appear here.',
              )
            else
              ...filtered.map((item) {
                final unread = _isUnread(item);
                final title =
                    (item['title'] ?? item['subject'] ?? 'Clinical Alert')
                        .toString()
                        .trim();
                final message =
                    (item['message'] ?? item['body'] ?? item['description'] ?? '')
                        .toString()
                        .trim();
                final rawDate =
                    (item['created_at'] ?? item['date'] ?? item['sent_at'] ?? '')
                        .toString()
                        .trim();
                final parsed = DateTime.tryParse(rawDate);
                final day = parsed != null
                    ? DateFormat('dd').format(parsed)
                    : '--';
                final month = parsed != null
                    ? DateFormat('MMM').format(parsed).toUpperCase()
                    : 'LOG';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        HapticUtils.selection();
                        _openDetail(item);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: unread
                                ? scheme.primary.withValues(alpha: 0.4)
                                : borderColor,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 50,
                              height: 54,
                              decoration: BoxDecoration(
                                color: chipBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    day,
                                    style: TextStyle(
                                      color: unread
                                          ? scheme.primary
                                          : scheme.onSurface,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      height: 1.05,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    month,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          title.isNotEmpty
                                              ? title
                                              : 'Clinical Alert',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: unread
                                                    ? FontWeight.w800
                                                    : FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      HospitalStatusBadge(
                                        label: unread ? 'Unread' : 'Read',
                                        color: unread
                                            ? scheme.primary
                                            : AppTheme.successColor,
                                      ),
                                    ],
                                  ),
                                  if (message.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      message,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ),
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
}
