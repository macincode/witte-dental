import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/dio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_utils.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../shared/widgets/hospital_ui.dart';
import '../shared/widgets/role_based_drawer.dart';

class ClinicMessagesScreen extends StatefulWidget {
  const ClinicMessagesScreen({super.key});

  @override
  State<ClinicMessagesScreen> createState() => _ClinicMessagesScreenState();
}

class _ClinicMessagesScreenState extends State<ClinicMessagesScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final TextEditingController _msgCtrl = TextEditingController();

  bool _loading = true;
  bool _sending = false;
  String _channel = 'in_app';
  List<Map<String, dynamic>> _threads = [];
  Map<String, dynamic>? _activeThread;
  List<Map<String, dynamic>> _messages = [];

  bool get _isPatient =>
      (_auth.currentUser?.roleId ?? 0) == AppConstants.roleIdPatient;

  @override
  void initState() {
    super.initState();
    _loadThreads();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  Future<void> _loadThreads() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get(ApiEndpoints.messageThreads);
      final body = res.data;
      if (body is Map && body['data'] is List && mounted) {
        final list = (body['data'] as List)
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        setState(() {
          _threads = list;
          if (_activeThread == null && list.isNotEmpty) {
            _activeThread = list.first;
          }
        });
        if (_activeThread != null) {
          await _loadMessages(_activeThread!['patient_id']);
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadMessages(dynamic patientId) async {
    if (patientId == null) return;
    try {
      final path = ApiEndpoints.messageThread.replaceAll('{id}', '$patientId');
      final res = await _api.get(path);
      final body = res.data;
      if (body is Map && body['data'] is List && mounted) {
        setState(() {
          _messages = (body['data'] as List)
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    final pid = _activeThread?['patient_id'];
    if (text.isEmpty || pid == null) return;
    HapticUtils.light();
    setState(() => _sending = true);
    try {
      final res = await _api.post(
        ApiEndpoints.messageSend,
        data: {
          'patient_id': pid,
          'body': text,
          'channel': _isPatient ? 'in_app' : _channel,
        },
      );
      if (res.statusCode != null && res.statusCode! < 300) {
        _msgCtrl.clear();
        await _loadMessages(pid);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final containerHigh = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.55);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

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
          children: [
            Text(
              _isPatient ? 'Clinic Direct Chat' : 'Patient Inbox',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 11,
                  color: scheme.primary,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Encrypted Messaging',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 10.5,
                    ),
                  ),
                ),
              ],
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
          if (!_isPatient)
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: containerHigh,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _channel,
                  isDense: true,
                  dropdownColor: cardColor,
                  icon: Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'in_app', child: Text('In-App')),
                    DropdownMenuItem(
                      value: 'whatsapp',
                      child: Text('WhatsApp'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      HapticUtils.selection();
                      setState(() => _channel = v);
                    }
                  },
                ),
              ),
            ),
          // Preserved Refresh action for reuse:
          // IconButton(
          //   icon: const Icon(Icons.refresh_rounded),
          //   onPressed: _loadThreads,
          // ),
          const SizedBox(width: 12),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (!_isPatient && _threads.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: cardColor,
                      border: Border(
                        bottom: BorderSide(
                          color: borderColor.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                    child: SizedBox(
                      height: 38,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _threads.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final t = _threads[idx];
                          final selected =
                              _activeThread?['patient_id'] == t['patient_id'];
                          return FilterChip(
                            selected: selected,
                            showCheckmark: false,
                            backgroundColor: containerHigh,
                            selectedColor: scheme.primary.withValues(
                              alpha: 0.14,
                            ),
                            side: BorderSide(
                              color: selected
                                  ? scheme.primary.withValues(alpha: 0.45)
                                  : borderColor,
                            ),
                            labelStyle: TextStyle(
                              color: selected
                                  ? scheme.primary
                                  : scheme.onSurface,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              fontSize: 12.5,
                            ),
                            label: Text('${t['patient_name'] ?? 'Patient'}'),
                            onSelected: (_) {
                              HapticUtils.selection();
                              setState(() => _activeThread = t);
                              _loadMessages(t['patient_id']);
                            },
                          );
                        },
                      ),
                    ),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    color: scheme.primary,
                    onRefresh: _loadThreads,
                    child: _messages.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 110),
                              HospitalEmptyState(
                                icon: Icons.mark_chat_unread_outlined,
                                title: 'No encrypted messages yet.',
                                subtitle: 'Start a conversation using the secure message box below.',
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                            itemCount: _messages.length,
                            itemBuilder: (_, idx) {
                              final m = _messages[idx];
                              final mine = _isPatient
                                  ? m['sender_type'] == 'patient'
                                  : m['sender_type'] != 'patient';
                              final senderName = (m['sender_name'] ?? '')
                                  .toString()
                                  .trim();
                              final channel = (m['channel'] ?? 'in_app')
                                  .toString()
                                  .trim();
                              final metaText = [
                                if (senderName.isNotEmpty) senderName,
                                channel,
                              ].join(' • ');

                              return Align(
                                alignment: mine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * 0.78,
                                  ),
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: mine
                                          ? scheme.primary
                                          : containerHigh,
                                      borderRadius: BorderRadius.only(
                                        topLeft: const Radius.circular(16),
                                        topRight: const Radius.circular(16),
                                        bottomLeft: Radius.circular(
                                          mine ? 16 : 4,
                                        ),
                                        bottomRight: Radius.circular(
                                          mine ? 4 : 16,
                                        ),
                                      ),
                                      border: mine
                                          ? null
                                          : Border.all(color: borderColor),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (metaText.isNotEmpty) ...[
                                          Text(
                                            metaText,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: mine
                                                  ? Colors.white.withValues(
                                                      alpha: 0.82,
                                                    )
                                                  : scheme.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                        ],
                                        Text(
                                          '${m['body'] ?? ''}',
                                          style: TextStyle(
                                            fontSize: 14,
                                            height: 1.35,
                                            color: mine
                                                ? Colors.white
                                                : scheme.onSurface,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: cardColor,
                    border: Border(
                      top: BorderSide(
                        color: borderColor.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _msgCtrl,
                              minLines: 1,
                              maxLines: 3,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurface,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Write an encrypted message...',
                                hintStyle: TextStyle(
                                  color: scheme.onSurfaceVariant.withValues(
                                    alpha: 0.75,
                                  ),
                                  fontSize: 13.5,
                                ),
                                filled: true,
                                fillColor: pureDark
                                    ? AppTheme.pureDarkBackgroundColor
                                    : (isDark
                                          ? scheme.surfaceContainerHighest
                                          : scheme.surfaceContainerHighest
                                                .withValues(alpha: 0.45)),
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 11,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide(color: borderColor),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide(color: borderColor),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide(
                                    color: scheme.primary,
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: FilledButton(
                              onPressed: _sending ? null : _send,
                              style: FilledButton.styleFrom(
                                padding: EdgeInsets.zero,
                                shape: const CircleBorder(),
                              ),
                              child: _sending
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.send_rounded, size: 19),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
