import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  bool _isLoading = true;
  String? _error;
  String _filter = 'all';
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

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await _api.get(ApiEndpoints.adminNotifications);
      final body = response.data;
      var rawList = <dynamic>[];
      if (body is List) {
        rawList = body;
      } else if (body is Map) {
        final data = body['notifications'] ?? body['data'];
        if (data is List) {
          rawList = data;
        } else if (data is Map && data['data'] is List) {
          rawList = data['data'] as List;
        }
      }

      if (mounted) {
        setState(() {
          _notifications = rawList
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to load notifications: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead(Map<String, dynamic> notification) async {
    final id = notification['id'];
    if (id == null) return;
    try {
      final endpoint = ApiEndpoints.markAdminNotificationRead.replaceAll(
        '{id}',
        id.toString(),
      );
      final response = await _api.post(endpoint, data: {});
      if (response.statusCode != null && response.statusCode! < 300) {
        HapticUtils.light();
        setState(() {
          notification['is_read'] = true;
          notification['read_at'] = DateTime.now().toIso8601String();
        });
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Could not mark notification as read: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      final response = await _api.post(
        ApiEndpoints.markAllAdminNotificationsRead,
        data: {},
      );
      if (response.statusCode != null && response.statusCode! < 300) {
        HapticUtils.medium();
        await _loadNotifications();
        Get.snackbar(
          'Done',
          'All notifications marked as read.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Could not mark all notifications as read: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  bool _isUnread(Map<String, dynamic> n) {
    if (n['is_read'] is bool) return !(n['is_read'] as bool);
    if (n['is_read'] is num) return (n['is_read'] as num) == 0;
    return n['read_at'] == null;
  }

  List<Map<String, dynamic>> get _filteredNotifications {
    if (_filter == 'unread') {
      return _notifications.where(_isUnread).toList();
    }
    if (_filter == 'read') {
      return _notifications.where((n) => !_isUnread(n)).toList();
    }
    return _notifications;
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
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.38 : 0.45);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final unreadCount = _notifications.where(_isUnread).length;
    final readCount = _notifications.length - unreadCount;
    final visible = _filteredNotifications;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Platform Notifications',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              _notifications.isEmpty
                  ? 'Tenant alerts & system activity'
                  : '$unreadCount unread • ${_notifications.length} total',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 0.8,
            color: borderColor.withValues(alpha: 0.65),
          ),
        ),
        actions: [
          if (unreadCount > 0) ...[
            AppBarActionButton(
              tooltip: 'Mark all read',
              icon: Icons.done_all_rounded,
              isAccent: true,
              onPressed: _markAllAsRead,
            ),
            const SizedBox(width: 12),
          ],
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: scheme.error.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: scheme.error,
                        size: 32,
                      ),
                      const SizedBox(height: 10),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _loadNotifications,
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : RefreshIndicator(
              color: scheme.primary,
              onRefresh: _loadNotifications,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final f in [
                          ('all', 'All (${_notifications.length})'),
                          ('unread', 'Unread ($unreadCount)'),
                          ('read', 'Read ($readCount)'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(f.$2),
                              selected: _filter == f.$1,
                              showCheckmark: false,
                              backgroundColor: cardColor,
                              selectedColor: scheme.primary.withValues(
                                alpha: 0.16,
                              ),
                              side: BorderSide(
                                color: _filter == f.$1
                                    ? scheme.primary
                                    : borderColor,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                              labelStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: _filter == f.$1
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: _filter == f.$1
                                    ? scheme.primary
                                    : scheme.onSurface,
                              ),
                              onSelected: (_) {
                                HapticUtils.selection();
                                setState(() => _filter = f.$1);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (visible.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 30,
                      ),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: HospitalEmptyState(
                        icon: Icons.notifications_none_rounded,
                        title: _notifications.isEmpty
                            ? 'No platform notifications.'
                            : 'No $_filter notifications',
                        subtitle: _notifications.isEmpty
                            ? 'SaaS tenant registrations, alerts, and status changes appear here.'
                            : 'Switch filter chips above to view all alerts.',
                      ),
                    )
                  else ...[
                    HospitalSectionHeader(
                      title: 'Alert Feed (${visible.length})',
                      subtitle: 'Tap any alert to inspect full message details',
                    ),
                    const SizedBox(height: 10),
                    for (final item in visible)
                      _buildNotificationCard(
                        context,
                        item: item,
                        cardColor: cardColor,
                        tileBg: tileBg,
                        borderColor: borderColor,
                        pureDark: pureDark,
                      ),
                  ],
                ],
              ),
            ),
    );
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
    final title = (item['title'] ?? item['type'] ?? 'Notification').toString();
    final message = (item['message'] ?? item['body'] ?? '').toString();
    final createdAt = (item['created_at'] ?? '').toString();
    final accent = unread ? scheme.primary : scheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtils.selection();
            HospitalDetailSheet.show(
              context,
              title: title,
              subtitle: createdAt,
              badge: unread ? 'Pending' : 'Processed',
              icon: Icons.notifications_active_outlined,
              fields: [
                HospitalDetailField(
                  label: 'Category / Type',
                  value: (item['type'] ?? 'Platform').toString(),
                  icon: Icons.label_outline_rounded,
                ),
              ],
              notesTitle: 'Notification Details',
              notes: message,
              actions: [
                if (unread)
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      _markAsRead(item);
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Mark as Read'),
                  ),
              ],
            );
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: unread
                    ? scheme.primary.withValues(alpha: 0.48)
                    : borderColor,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: unread
                        ? scheme.primary.withValues(
                            alpha: pureDark ? 0.22 : 0.12,
                          )
                        : tileBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    unread
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    color: accent,
                    size: 20,
                  ),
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
                          ),
                          if (createdAt.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                createdAt,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: unread
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                      if (message.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (unread) ...[
                  IconButton(
                    tooltip: 'Mark as read',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _markAsRead(item),
                    icon: Icon(
                      Icons.check_circle_outline_rounded,
                      size: 20,
                      color: scheme.primary,
                    ),
                  ),
                ],
                Container(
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
