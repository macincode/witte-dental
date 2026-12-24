import 'dart:async' show unawaited;

import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/services/notification_badge_service.dart';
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
  bool _isMarkingAll = false;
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
    if (user == null) return AppConstants.rolePatient;
    if (_auth.isAdmin || _auth.isAdminStaff) return AppConstants.roleAdmin;
    return _auth.getRoleFromRoleId(user.roleId);
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final selectedMemberId = _auth.isPatient
          ? int.tryParse('${_auth.selectedMember?['id'] ?? ''}')
          : null;
      final response = await _api.get(
        ApiEndpoints.notifications,
        queryParameters: {
          'scope': 'all',
          'days': 90,
          'limit': 200,
          if (selectedMemberId != null && selectedMemberId > 0)
            'member_id': selectedMemberId,
        },
        options: Options(
          validateStatus: (s) => s != null && s < 500,
          extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
        ),
      );
      if ((response.statusCode ?? 500) >= 400) {
        if (mounted) {
          setState(
            () => _error =
                'Unable to load notifications (HTTP ${response.statusCode}).',
          );
        }
        return;
      }
      final body = response.data;
      if (mounted) {
        final parsed = NotificationBadgeService.parseNotificationsList(body);
        setState(() {
          _notifications = parsed;
        });
        NotificationBadgeService.setCount(parsed.where(_isUnread).length);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Unable to load notifications: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _isUnread(Map<String, dynamic> item) =>
      NotificationBadgeService.isUnread(item, roleSlug: _roleSlug());

  Future<void> _markAsRead(Map<String, dynamic> item) async {
    if (!_isUnread(item)) return;
    final rawNotifId = item['notification_id'] ?? item['id'];
    final notifId = int.tryParse('${rawNotifId ?? ''}');

    if (mounted) {
      setState(() {
        item['is_read'] = true;
        item['read_at'] = DateTime.now().toIso8601String();
        item['status'] = 'read';
      });
      NotificationBadgeService.setCount(_notifications.where(_isUnread).length);
    }

    if (notifId == null || notifId <= 0) return;
    await _syncReadOnServer(notifId);
  }

  Future<void> _markAllAsRead() async {
    final unreadItems = _notifications.where(_isUnread).toList();
    if (unreadItems.isEmpty || _isMarkingAll) return;

    HapticUtils.medium();
    final nowIso = DateTime.now().toIso8601String();

    setState(() {
      _isMarkingAll = true;
      for (final item in unreadItems) {
        item['is_read'] = true;
        item['read_at'] = nowIso;
        item['status'] = 'read';
      }
    });
    NotificationBadgeService.setCount(0);

    try {
      if (_auth.isSuperAdmin) {
        await _api.post(
          ApiEndpoints.markAllAdminNotificationsRead,
          data: const <String, dynamic>{},
          options: Options(
            validateStatus: (s) => s != null && s <= 599,
            extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
          ),
        );
      } else {
        final selectedMemberId = _auth.isPatient
            ? int.tryParse('${_auth.selectedMember?['id'] ?? ''}')
            : null;
        await _api.post(
          ApiEndpoints.markAllNotificationsRead,
          data: {
            'scope': 'all',
            if (selectedMemberId != null && selectedMemberId > 0)
              'member_id': selectedMemberId,
          },
          options: Options(
            validateStatus: (s) => s != null && s <= 599,
            extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
          ),
        );
      }
    } catch (_) {
      // Already marked read locally; avoid blocking the UI on server error.
    } finally {
      if (mounted) {
        setState(() => _isMarkingAll = false);
      }
    }
  }

  Future<void> _syncReadOnServer(int notifId) async {
    try {
      await _api.post(
        _auth.isSuperAdmin
            ? ApiEndpoints.markAdminNotificationRead.replaceAll(
                '{id}',
                notifId.toString(),
              )
            : ApiEndpoints.markNotificationRead.replaceAll(
                '{id}',
                notifId.toString(),
              ),
        data: const <String, dynamic>{},
        options: Options(
          validateStatus: (s) => s != null && s <= 599,
          extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
        ),
      );
    } catch (_) {
      // Already marked read locally; avoid hijacking the UI on server error.
    }
  }

  _NotificationVisual _visualSpec(
    Map<String, dynamic> item,
    ColorScheme scheme,
  ) {
    final rawType = (item['type'] ?? item['category'] ?? '').toString().trim();
    final combined =
        '${rawType.toLowerCase()} ${(item['title'] ?? '').toString().toLowerCase()} ${(item['message'] ?? item['body'] ?? '').toString().toLowerCase()}';

    if (combined.contains('appoint') ||
        combined.contains('booking') ||
        combined.contains('schedule') ||
        combined.contains('visit')) {
      return _NotificationVisual(
        icon: Icons.event_available_rounded,
        color: scheme.primary,
        category: _formatTypeLabel(rawType, fallback: 'Appointment'),
      );
    }
    if (combined.contains('pay') ||
        combined.contains('bill') ||
        combined.contains('invoice') ||
        combined.contains('receipt') ||
        combined.contains('refund')) {
      return _NotificationVisual(
        icon: Icons.receipt_long_rounded,
        color: AppTheme.successColor,
        category: _formatTypeLabel(rawType, fallback: 'Billing'),
      );
    }
    if (combined.contains('enquir') ||
        combined.contains('inquir') ||
        combined.contains('support')) {
      return _NotificationVisual(
        icon: Icons.support_agent_rounded,
        color: scheme.tertiary,
        category: _formatTypeLabel(rawType, fallback: 'Enquiry'),
      );
    }
    if (combined.contains('lab') ||
        combined.contains('rx') ||
        combined.contains('prescri') ||
        combined.contains('scan') ||
        combined.contains('clinical') ||
        combined.contains('recall') ||
        combined.contains('tele')) {
      return _NotificationVisual(
        icon: Icons.medical_information_rounded,
        color: scheme.secondary,
        category: _formatTypeLabel(rawType, fallback: 'Clinical'),
      );
    }
    if (combined.contains('urgent') ||
        combined.contains('warn') ||
        combined.contains('system')) {
      return _NotificationVisual(
        icon: Icons.campaign_rounded,
        color: AppTheme.warningColor,
        category: _formatTypeLabel(rawType, fallback: 'System'),
      );
    }
    return _NotificationVisual(
      icon: _isUnread(item)
          ? Icons.notifications_active_rounded
          : Icons.notifications_none_rounded,
      color: scheme.primary,
      category: _formatTypeLabel(rawType, fallback: 'Alert'),
    );
  }

  String _formatTypeLabel(String rawType, {required String fallback}) {
    if (rawType.isEmpty) return fallback;
    final cleaned = rawType.replaceAll(RegExp('[_-]+'), ' ').trim();
    if (cleaned.isEmpty) return fallback;
    return cleaned
        .split(RegExp(r'\s+'))
        .map(
          (w) => w.isEmpty
              ? ''
              : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  DateTime? _parseTimestamp(Map<String, dynamic> item) {
    final rawDate =
        (item['created_at'] ?? item['date'] ?? item['sent_at'] ?? '')
            .toString()
            .trim();
    return DateTime.tryParse(rawDate);
  }

  String _rawTimestamp(Map<String, dynamic> item) =>
      (item['created_at'] ?? item['date'] ?? item['sent_at'] ?? '')
          .toString()
          .trim();

  String _formatRelativeTimestamp(Map<String, dynamic> item) {
    final parsed = _parseTimestamp(item);
    if (parsed == null) {
      final raw = _rawTimestamp(item);
      return raw.isNotEmpty ? raw : 'Recent';
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(parsed.year, parsed.month, parsed.day);
    final diffDays = today.difference(target).inDays;
    final timeStr = DateFormat('hh:mm a').format(parsed);
    if (diffDays == 0) return 'Today · $timeStr';
    if (diffDays == 1) return 'Yesterday · $timeStr';
    if (parsed.year == now.year) {
      return '${DateFormat('dd MMM').format(parsed)} · $timeStr';
    }
    return '${DateFormat('dd MMM yyyy').format(parsed)} · $timeStr';
  }

  String _sectionBucket(DateTime? parsed) {
    if (parsed == null) return 'Recent';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(parsed.year, parsed.month, parsed.day);
    final diffDays = today.difference(target).inDays;
    if (diffDays <= 0) return 'Today';
    if (diffDays == 1) return 'Yesterday';
    if (diffDays <= 7) return 'This Week';
    return 'Earlier';
  }

  void _openDetail(Map<String, dynamic> item) {
    final wasUnread = _isUnread(item);
    unawaited(_markAsRead(item));

    final scheme = Theme.of(context).colorScheme;
    final visual = _visualSpec(item, scheme);
    final title = (item['title'] ?? item['subject'] ?? 'Clinical Alert')
        .toString()
        .trim();
    final message =
        (item['message'] ?? item['body'] ?? item['description'] ?? '-')
            .toString()
            .trim();
    final parsed = _parseTimestamp(item);
    final rawDate = _rawTimestamp(item);
    final dateText = parsed != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(parsed)
        : (rawDate.isNotEmpty ? rawDate : '-');

    HospitalDetailSheet.show(
      context,
      title: title.isNotEmpty ? title : 'Clinical Alert',
      subtitle: dateText,
      badge: wasUnread ? 'Marked Read' : 'Read',
      icon: visual.icon,
      fields: [
        HospitalDetailField(
          label: 'Category',
          value: visual.category,
          icon: Icons.label_outline_rounded,
        ),
        HospitalDetailField(
          label: 'Received',
          value: dateText,
          icon: Icons.schedule_rounded,
        ),
        HospitalDetailField(
          label: 'Status',
          value: _isUnread(item) ? 'Unread' : 'Read',
          icon: Icons.mark_email_read_outlined,
        ),
      ],
      notesTitle: 'Notification Details',
      notes: message.isNotEmpty ? message : '-',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final tileBg = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.38 : 0.55,
          );
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final activeBranch = (_auth.currentHospital?['name'] ?? '')
        .toString()
        .trim();
    final unreadCount = _notifications.where(_isUnread).length;
    final readCount = _notifications.length - unreadCount;
    final filtered = switch (_filter) {
      'Unread' => _notifications.where(_isUnread).toList(),
      'Read' => _notifications.where((item) => !_isUnread(item)).toList(),
      _ => _notifications,
    };

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: ThemeAwareAppBar(
        title: 'Notifications',
        subtitle: activeBranch.isNotEmpty ? activeBranch : 'Inbox & Alerts',
        showDrawerLogo: true,
        actions: [
          if (unreadCount > 0) ...[
            AppBarActionButton(
              tooltip: 'Mark all as read',
              icon: Icons.done_all_rounded,
              isAccent: true,
              onPressed: _markAllAsRead,
            ),
            const SizedBox(width: 12),
          ],
        ],
      ),
      body: RefreshIndicator(
        color: scheme.primary,
        onRefresh: _loadNotifications,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            if (!_isLoading && _error == null && _notifications.isNotEmpty) ...[
              _buildInboxSummaryCard(
                context,
                unreadCount: unreadCount,
                totalCount: _notifications.length,
                cardColor: cardColor,
                tileBg: tileBg,
                borderColor: borderColor,
                pureDark: pureDark,
              ),
              const SizedBox(height: 12),
            ],
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final chip in [
                    ('All', _notifications.length),
                    ('Unread', unreadCount),
                    ('Read', readCount),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: _filter == chip.$1,
                        showCheckmark: false,
                        backgroundColor: cardColor,
                        selectedColor: scheme.primary.withValues(
                          alpha: pureDark ? 0.20 : 0.14,
                        ),
                        side: BorderSide(
                          color: _filter == chip.$1
                              ? scheme.primary.withValues(alpha: 0.7)
                              : borderColor,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                        labelStyle: TextStyle(
                          color: _filter == chip.$1
                              ? scheme.primary
                              : scheme.onSurface,
                          fontWeight: _filter == chip.$1
                              ? FontWeight.w700
                              : FontWeight.w600,
                          fontSize: 12.5,
                        ),
                        label: Text('${chip.$1} (${chip.$2})'),
                        onSelected: (_) {
                          HapticUtils.selection();
                          setState(() => _filter = chip.$1);
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 56),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppTheme.errorColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppTheme.errorColor,
                      size: 32,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _loadNotifications,
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              )
            else if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 28,
                ),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: HospitalEmptyState(
                  icon: _filter == 'Unread'
                      ? Icons.mark_email_read_outlined
                      : Icons.notifications_none_rounded,
                  title: _filter == 'Unread'
                      ? 'All caught up'
                      : _filter == 'Read'
                      ? 'No read alerts yet'
                      : 'No notifications yet',
                  subtitle: _filter == 'Unread'
                      ? 'You have no unread clinical or billing alerts.'
                      : _filter == 'Read'
                      ? 'Opened notifications appear here for reference.'
                      : 'Appointment reminders, receipts, and clinic alerts appear here.',
                ),
              )
            else
              ..._buildGroupedFeed(
                context,
                items: filtered,
                cardColor: cardColor,
                tileBg: tileBg,
                borderColor: borderColor,
                pureDark: pureDark,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInboxSummaryCard(
    BuildContext context, {
    required int unreadCount,
    required int totalCount,
    required Color cardColor,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasUnread = unreadCount > 0;
    final accent = hasUnread ? scheme.primary : AppTheme.successColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasUnread
              ? scheme.primary.withValues(alpha: 0.35)
              : borderColor,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: pureDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              hasUnread
                  ? Icons.notifications_active_rounded
                  : Icons.verified_rounded,
              color: accent,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasUnread
                      ? '$unreadCount unread of $totalCount alerts'
                      : 'All $totalCount alerts read',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasUnread
                      ? 'Tap any alert to inspect details'
                      : 'Inbox is up to date',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (hasUnread) ...[
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: _isMarkingAll ? null : _markAllAsRead,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.done_all_rounded, size: 16),
              label: const Text(
                'Mark all read',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildGroupedFeed(
    BuildContext context, {
    required List<Map<String, dynamic>> items,
    required Color cardColor,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final widgets = <Widget>[];
    String? activeSection;

    for (final item in items) {
      final bucket = _sectionBucket(_parseTimestamp(item));
      if (bucket != activeSection) {
        if (activeSection != null) {
          widgets.add(const SizedBox(height: 6));
        }
        activeSection = bucket;
        widgets.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
            child: Text(
              bucket.toUpperCase(),
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                fontSize: 11,
              ),
            ),
          ),
        );
      }

      widgets.add(
        _buildNotificationCard(
          context,
          item: item,
          cardColor: cardColor,
          tileBg: tileBg,
          borderColor: borderColor,
          pureDark: pureDark,
        ),
      );
    }

    return widgets;
  }

  Widget _buildNotificationCard(
    BuildContext context, {
    required Map<String, dynamic> item,
    required Color cardColor,
    required Color tileBg,
    required Color borderColor,
    required bool pureDark,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final unread = _isUnread(item);
    final visual = _visualSpec(item, scheme);
    final title = (item['title'] ?? item['subject'] ?? 'Clinical Alert')
        .toString()
        .trim();
    final message =
        (item['message'] ?? item['body'] ?? item['description'] ?? '')
            .toString()
            .trim();
    final timeLabel = _formatRelativeTimestamp(item);
    final cardSurface = unread
        ? Color.alphaBlend(
            scheme.primary.withValues(alpha: pureDark ? 0.08 : 0.035),
            cardColor,
          )
        : cardColor;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardSurface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.selection();
            _openDetail(item);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: unread
                    ? scheme.primary.withValues(alpha: 0.45)
                    : borderColor,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: unread
                            ? visual.color.withValues(
                                alpha: pureDark ? 0.22 : 0.13,
                              )
                            : tileBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: unread
                              ? visual.color.withValues(alpha: 0.28)
                              : borderColor.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Icon(
                        visual.icon,
                        color: unread ? visual.color : scheme.onSurfaceVariant,
                        size: 20,
                      ),
                    ),
                    if (unread)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: cardSurface, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          HospitalStatusBadge(
                            label: unread ? 'Unread' : 'Read',
                            color: unread
                                ? scheme.primary
                                : AppTheme.successColor,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${visual.category} · $timeLabel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title.isNotEmpty ? title : 'Clinical Alert',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: unread
                              ? FontWeight.w800
                              : FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                      if (message.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: tileBg,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationVisual {
  const _NotificationVisual({
    required this.icon,
    required this.color,
    required this.category,
  });

  final IconData icon;
  final Color color;
  final String category;
}
