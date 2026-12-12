import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/services/dio_service.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';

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
  List<Map<String, dynamic>> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadNotifications();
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

  @override
  Widget build(BuildContext context) {
    final hasUnread = _notifications.any(_isUnread);

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: const Text('Platform Notifications'),
        actions: [
          const HospitalThemeAction(),
          if (hasUnread)
            TextButton.icon(
              onPressed: _markAllAsRead,
              icon: const Icon(Icons.done_all),
              label: const Text('Mark all read'),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _loadNotifications,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadNotifications,
              child: _notifications.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 140),
                        Center(child: Text('No platform notifications.')),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _notifications.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = _notifications[index];
                        final unread = _isUnread(item);
                        final title =
                            (item['title'] ?? item['type'] ?? 'Notification')
                                .toString();
                        final message = (item['message'] ?? item['body'] ?? '')
                            .toString();
                        final createdAt = (item['created_at'] ?? '').toString();

                        return Card(
                          elevation: unread ? 2 : 0.5,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: unread
                                  ? Theme.of(context)
                                        .colorScheme
                                        .primaryContainer
                                  : Colors.grey.withValues(alpha: 0.15),
                              child: Icon(
                                unread
                                    ? Icons.notifications_active
                                    : Icons.notifications_none,
                              ),
                            ),
                            title: Text(
                              title,
                              style: TextStyle(
                                fontWeight: unread
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (message.isNotEmpty) Text(message),
                                if (createdAt.isNotEmpty)
                                  Text(
                                    createdAt,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                              ],
                            ),
                            trailing: unread
                                ? IconButton(
                                    tooltip: 'Mark as read',
                                    icon: const Icon(
                                      Icons.check_circle_outline,
                                    ),
                                    onPressed: () => _markAsRead(item),
                                  )
                                : null,
                            onTap: () {
                              HospitalDetailSheet.show(
                                context,
                                title: title,
                                subtitle: createdAt,
                                badge: unread ? 'Pending' : 'Processed',
                                icon: Icons.notifications_active_outlined,
                                fields: [
                                  HospitalDetailField(
                                    label: 'Category / Type',
                                    value: (item['type'] ?? 'Platform')
                                        .toString(),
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
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
