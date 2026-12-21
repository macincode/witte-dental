import 'dart:async' show unawaited;

import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/hospital_ui.dart';
import '../../../shared/widgets/role_based_drawer.dart';
import '../../../shared/widgets/theme_aware_app_bar.dart';

class WitteCopilotScreen extends StatefulWidget {
  const WitteCopilotScreen({super.key});

  @override
  State<WitteCopilotScreen> createState() => _WitteCopilotScreenState();
}

class _WitteCopilotScreenState extends State<WitteCopilotScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  bool _loadingMeta = true;
  bool _loadingSession = false;
  bool _sending = false;
  int? _activeSessionId;
  String? _activeSessionTitle;
  List<Map<String, dynamic>> _commands = [];
  Map<String, dynamic> _aiConfig = {};
  List<Map<String, dynamic>> _sessions = [];
  List<Map<String, dynamic>> _messages = [];
  Worker? _hospitalWorker;

  @override
  void initState() {
    super.initState();
    _hospitalWorker = ever(_auth.hospitalSwitchVersion, (_) {
      if (mounted) unawaited(_bootstrap());
    });
    _bootstrap();
  }

  @override
  void dispose() {
    _hospitalWorker?.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  bool _isPureDark(BuildContext context) {
    return (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
  }

  static final Options _silentGetOptions = Options(
    validateStatus: (s) => s != null && s <= 499,
    receiveTimeout: const Duration(seconds: 30),
    extra: const {'suppressErrorPage': true, 'retryOnConnectionReset': true},
  );

  Future<dynamic> _safeGetWithRetry(String path) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final res = await _api.get(path, options: _silentGetOptions);
        final status = res.statusCode ?? 500;
        if (status < 300 && res.data != null) {
          return res.data;
        }
      } catch (_) {
        // Retry once cleanly below
      }
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    return null;
  }

  Future<void> _bootstrap() async {
    setState(() => _loadingMeta = true);
    try {
      // Load commands and sessions independently so a cold-start 500 on one
      // never discards the other's data or pops ErrorPage.
      final results = await Future.wait<dynamic>([
        _safeGetWithRetry(ApiEndpoints.copilotCommands),
        _safeGetWithRetry(ApiEndpoints.copilotSessions),
      ]);
      final cmdData = results[0];
      final sessData = results[1];
      if (cmdData is Map && cmdData['status'] == true) {
        _commands = ((cmdData['commands'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        if (cmdData['ai_config'] is Map) {
          _aiConfig = Map<String, dynamic>.from(cmdData['ai_config'] as Map);
        }
      }
      if (sessData is Map && sessData['data'] is List) {
        _sessions = ((sessData['data'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
    } catch (_) {
      // Allow interactive retry via send
    } finally {
      if (mounted) setState(() => _loadingMeta = false);
    }
  }

  List<Map<String, dynamic>> _effectiveCommands() {
    if (_commands.isNotEmpty) return _commands;
    if (_auth.isPatient) {
      return const [
        {
          'command': 'My upcoming visits',
          'label': 'Upcoming Schedule',
          'description': 'Check confirmed appointments and clinic branch.',
        },
        {
          'command': 'Pending payments',
          'label': 'Bills & Balance',
          'description': 'Review open invoices, receipts, and balance due.',
        },
        {
          'command': 'My prescriptions',
          'label': 'Active Prescriptions',
          'description': 'View recent medications and dosage notes.',
        },
        {
          'command': 'Lab cases status',
          'label': 'Crowns & Aligners',
          'description': 'Track lab delivery status and next try-in step.',
        },
      ];
    }
    return const [
      {
        'command': '/today',
        'label': "Today's Clinic Schedule",
        'description': 'Appointments, chair queue load, and arrivals.',
      },
      {
        'command': '/dues',
        'label': 'Pending Patient Dues',
        'description': 'Outstanding balances and follow-up collections.',
      },
      {
        'command': '/summary',
        'label': 'Weekly Operations Pulse',
        'description': 'Visits completed, revenue trend, and highlights.',
      },
      {
        'command': '/alerts',
        'label': 'Priority Clinical Signals',
        'description': 'Overdue lab cases, FEFO expiry, and recalls.',
      },
    ];
  }

  Future<void> _sendQuery([String? overrideText]) async {
    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty || _sending) return;

    if (overrideText == null) {
      _inputCtrl.clear();
    }
    HapticUtils.light();

    setState(() {
      _sending = true;
      _activeSessionTitle ??= text;
      _messages.add({'sender': 'user', 'content': text});
    });
    _scrollToBottom();

    try {
      final res = await _api.post(
        ApiEndpoints.copilotChat,
        data: {
          'query': text,
          if (_activeSessionId != null) 'session_id': _activeSessionId,
        },
        options: Options(
          validateStatus: (s) => s != null && s <= 499,
          extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
        ),
      );
      if (res.data is Map && res.data['status'] == true) {
        final d = res.data as Map;
        _activeSessionId = d['session_id'] is int
            ? d['session_id'] as int
            : int.tryParse(d['session_id']?.toString() ?? '') ??
                  _activeSessionId;
        _messages.add({
          'sender': 'assistant',
          'content': (d['answer'] ?? '').toString(),
          'provider_used': (d['provider_used'] ?? 'local-deterministic')
              .toString(),
          'citations': ((d['citations'] as List?) ?? const [])
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList(),
        });
        unawaited(_refreshSessions());
      } else {
        _messages.add({
          'sender': 'assistant',
          'content':
              'Could not process that request right now. Please try again in a moment.',
          'provider_used': 'error',
          'retry_query': text,
        });
      }
    } catch (_) {
      _messages.add({
        'sender': 'assistant',
        'content':
            'Unable to reach the assistant right now. Check your connection and tap Retry.',
        'provider_used': 'error',
        'retry_query': text,
      });
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToBottom();
      }
    }
  }

  Future<void> _refreshSessions() async {
    final data = await _safeGetWithRetry(ApiEndpoints.copilotSessions);
    if (data is Map && data['data'] is List && mounted) {
      setState(() {
        _sessions = ((data['data'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      });
    }
  }

  Future<void> _loadSession(int sessionId, {String? title}) async {
    if (_loadingSession) return;
    setState(() => _loadingSession = true);
    try {
      final data = await _safeGetWithRetry(
        '${ApiEndpoints.copilotSessions}/$sessionId',
      );
      if (!mounted) return;
      if (data is Map && data['status'] == true) {
        setState(() {
          _activeSessionId = sessionId;
          _activeSessionTitle = (data['title'] ?? title ?? 'Saved Session')
              .toString();
          _messages = ((data['messages'] as List?) ?? const [])
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList();
        });
        _scrollToBottom();
      } else {
        Get.snackbar(
          'Session Unavailable',
          'Unable to load this conversation right now.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (mounted) setState(() => _loadingSession = false);
    }
  }

  void _startNewConversation() {
    HapticUtils.selection();
    setState(() {
      _activeSessionId = null;
      _activeSessionTitle = null;
      _messages = [];
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _navigateCitation(String? route) {
    if (route == null || route.isEmpty) return;
    if (route.contains('witte-scanner')) {
      Get.toNamed(AppConstants.witteScannerRoute);
    } else if (route.contains('waitlist')) {
      Get.toNamed(AppConstants.waitlistRoute);
    } else if (route.contains('tele-dentistry')) {
      Get.toNamed(AppConstants.teleDentistryRoute);
    } else if (route.contains('accounts')) {
      Get.toNamed(AppConstants.billings);
    } else if (route.contains('appointments/book')) {
      Get.toNamed(AppConstants.patientBookAppointmentRoute);
    } else if (route.contains('appointments')) {
      Get.toNamed(AppConstants.appointmentScreen);
    } else if (route.contains('queue')) {
      Get.toNamed(AppConstants.chairsideQueueRoute);
    } else if (route.contains('supply-chain')) {
      Get.toNamed(AppConstants.supplyChainRoute);
    } else if (route.contains('memberships')) {
      Get.toNamed(AppConstants.membershipsRoute);
    } else if (route.contains('loyalty-wallet')) {
      Get.toNamed(AppConstants.loyaltyWalletRoute);
    } else if (route.contains('patients')) {
      Get.toNamed(AppConstants.patientScreen);
    }
  }

  String _formatProviderLabel(dynamic raw) {
    final val = (raw ?? '').toString().trim().toLowerCase();
    if (val == 'error') return 'Attention';
    if (val.isEmpty || val == 'local-deterministic' || val == 'local') {
      return _auth.isPatient ? 'Care Assistant' : 'Clinical Assistant';
    }
    return _auth.isPatient ? 'AI Care Assistant' : 'AI Clinical Co-Pilot';
  }

  String _formatSessionTimestamp(Map<String, dynamic> session) {
    final raw =
        (session['updated_at'] ??
                session['last_message_at'] ??
                session['created_at'] ??
                '')
            .toString()
            .trim();
    if (raw.isEmpty) return '';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    final local = parsed.toLocal();
    final now = DateTime.now();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return 'Today, ${DateFormat('hh:mm a').format(local)}';
    }
    return DateFormat('dd MMM, hh:mm a').format(local);
  }

  Future<void> _openSessionsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _isPureDark(context)
          ? AppTheme.pureDarkBackgroundColor
          : Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CopilotSessionsSheet(
        sessions: _sessions,
        activeSessionId: _activeSessionId,
        isPureDark: _isPureDark,
        formatProviderLabel: _formatProviderLabel,
        formatSessionTimestamp: _formatSessionTimestamp,
        onRefresh: () async {
          await _refreshSessions();
          return _sessions;
        },
        onNewChat: _startNewConversation,
        onSelectSession: (sid, title) =>
            unawaited(_loadSession(sid, title: title)),
      ),
    );
  }

  Future<void> _openClinicalIntakeSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _isPureDark(context)
          ? AppTheme.pureDarkBackgroundColor
          : Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ClinicalIntakeSheet(
        api: _api,
        isPureDark: _isPureDark,
        onContinueInChat: (cc) =>
            unawaited(_sendQuery('Differential review for: $cc')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    final appBarColor = pureDark
        ? AppTheme.pureDarkBackgroundColor
        : scheme.surface;
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : isDark
        ? AppTheme.darkThemeSurfaceColor
        : AppTheme.lightThemeSurfaceColor;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final isByok =
        _aiConfig['ai_mode'] == 'byok_hybrid' &&
        (_aiConfig['provider'] ?? 'none') != 'none';
    final canOpenScanner = !_auth.isPatient && !_auth.isSuperAdmin;
    final prompts = _effectiveCommands();

    return Scaffold(
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: appBarColor,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _auth.isPatient ? 'AI Care Assistant' : 'AI Clinical Co-Pilot',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Text(
              isByok
                  ? (_auth.isPatient
                        ? 'Smart Care Assistant'
                        : 'AI-Assisted Clinical Support')
                  : (_auth.isPatient
                        ? 'Patient Care Assistant'
                        : 'Workspace Clinical Assistant'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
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
          if (canOpenScanner) ...[
            AppBarActionButton(
              tooltip: 'Witte Scanner',
              icon: Icons.radar_rounded,
              onPressed: () {
                HapticUtils.light();
                Get.toNamed(AppConstants.witteScannerRoute);
              },
            ),
            const SizedBox(width: 8),
          ],
          AppBarActionButton(
            tooltip: 'History & New Chat',
            icon: Icons.history_rounded,
            onPressed: () {
              HapticUtils.light();
              unawaited(_openSessionsSheet());
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          // Quick command prompts strip
          if (prompts.isNotEmpty)
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: pureDark ? AppTheme.pureDarkBackgroundColor : null,
                border: Border(bottom: BorderSide(color: borderColor)),
              ),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: prompts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final cmd = prompts[idx];
                  final cmdText = (cmd['command'] ?? '').toString();
                  return Center(
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: cardColor,
                      side: BorderSide(color: borderColor),
                      avatar: Icon(
                        Icons.bolt_rounded,
                        size: 14,
                        color: scheme.primary,
                      ),
                      label: Text(
                        cmdText,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: _sending
                          ? null
                          : () => unawaited(_sendQuery(cmdText)),
                    ),
                  );
                },
              ),
            ),

          if (_messages.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: cardColor,
                border: Border(
                  bottom: BorderSide(color: borderColor.withValues(alpha: 0.7)),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.forum_outlined,
                    size: 15,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _activeSessionTitle?.isNotEmpty == true
                          ? _activeSessionTitle!
                          : 'Active Conversation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: _sending ? null : _startNewConversation,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('New Chat'),
                  ),
                ],
              ),
            ),

          Expanded(
            child: (_loadingMeta && _messages.isEmpty) || _loadingSession
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: pureDark
                              ? cardColor
                              : scheme.primary.withValues(
                                  alpha: isDark ? 0.14 : 0.08,
                                ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: scheme.primary.withValues(
                              alpha: pureDark ? 0.45 : 0.25,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: scheme.primary.withValues(
                                      alpha: 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(
                                    _auth.isPatient
                                        ? Icons.auto_awesome_rounded
                                        : Icons.medical_services_outlined,
                                    size: 18,
                                    color: scheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _auth.isPatient
                                        ? 'Your Private Care Assistant'
                                        : 'Clinical Co-Pilot Workspace',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                HospitalStatusBadge(
                                  label: isByok ? 'HYBRID AI' : 'PRIVATE',
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _auth.isPatient
                                  ? 'Select a quick prompt below or ask a question about your upcoming visits, prescriptions, lab cases, or payments.'
                                  : 'Select a quick command below or ask in plain language about appointments, pending dues, UHID patient records, or daily clinic performance.',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            if (!_auth.isPatient) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  FilledButton.tonalIcon(
                                    onPressed: () {
                                      HapticUtils.light();
                                      unawaited(_openClinicalIntakeSheet());
                                    },
                                    icon: const Icon(
                                      Icons.medical_information_outlined,
                                      size: 17,
                                    ),
                                    label: const Text('Symptom & CDT/ICD-10'),
                                  ),
                                  if (_sessions.isNotEmpty)
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        HapticUtils.light();
                                        unawaited(_openSessionsSheet());
                                      },
                                      icon: const Icon(
                                        Icons.history_rounded,
                                        size: 17,
                                      ),
                                      label: Text(
                                        'History (${_sessions.length})',
                                      ),
                                    ),
                                ],
                              ),
                            ] else if (_sessions.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: () {
                                  HapticUtils.light();
                                  unawaited(_openSessionsSheet());
                                },
                                icon: const Icon(
                                  Icons.history_rounded,
                                  size: 17,
                                ),
                                label: Text(
                                  'Past Conversations (${_sessions.length})',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      HospitalSectionHeader(
                        title: _auth.isPatient
                            ? 'Suggested Care Questions'
                            : 'Quick Clinical Commands',
                      ),
                      const SizedBox(height: 10),
                      ...prompts
                          .take(6)
                          .map(
                            (cmd) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Material(
                                color: cardColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(color: borderColor),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: ListTile(
                                  dense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 4,
                                  ),
                                  leading: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: scheme.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.auto_awesome_outlined,
                                      size: 17,
                                      color: scheme.primary,
                                    ),
                                  ),
                                  title: Text(
                                    '${cmd['command']} — ${cmd['label']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  subtitle: Text(
                                    (cmd['description'] ?? '').toString(),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  trailing: Icon(
                                    Icons.north_east_rounded,
                                    size: 16,
                                    color: scheme.primary,
                                  ),
                                  onTap: () => unawaited(
                                    _sendQuery(
                                      (cmd['command'] ?? '').toString(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                    ],
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(14),
                    itemCount: _messages.length + (_sending ? 1 : 0),
                    itemBuilder: (_, idx) {
                      if (idx >= _messages.length) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                _auth.isPatient
                                    ? 'Checking your care details...'
                                    : 'Preparing clinical insights...',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      final m = _messages[idx];
                      final isUser = m['sender'] == 'user';
                      final isError = m['provider_used'] == 'error';
                      final citations = ((m['citations'] as List?) ?? const [])
                          .whereType<Map>()
                          .map(Map<String, dynamic>.from)
                          .toList();
                      final rawAnswer = (m['content'] ?? '').toString();
                      final cleanAnswer = rawAnswer
                          .replaceAll(RegExp(r'^#{1,6}\s+', multiLine: true), '')
                          .replaceAll('**', '')
                          .replaceAll('`', '');

                      if (isUser) {
                        return Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.of(context).size.width * 0.84,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(16),
                                topRight: Radius.circular(4),
                                bottomLeft: Radius.circular(16),
                                bottomRight: Radius.circular(16),
                              ),
                            ),
                            child: SelectableText(
                              cleanAnswer,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.4,
                                color: scheme.onPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        );
                      }

                      return Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.92,
                          ),
                          decoration: BoxDecoration(
                            color: isError
                                ? scheme.error.withValues(alpha: 0.08)
                                : cardColor,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(4),
                              topRight: Radius.circular(16),
                              bottomLeft: Radius.circular(16),
                              bottomRight: Radius.circular(16),
                            ),
                            border: Border.all(
                              color: isError
                                  ? scheme.error.withValues(alpha: 0.45)
                                  : borderColor,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isError
                                        ? Icons.error_outline_rounded
                                        : Icons.auto_awesome_rounded,
                                    size: 14,
                                    color: isError
                                        ? scheme.error
                                        : scheme.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _formatProviderLabel(m['provider_used']),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: isError
                                            ? scheme.error
                                            : scheme.primary,
                                      ),
                                    ),
                                  ),
                                  if (!isError && cleanAnswer.isNotEmpty)
                                    InkWell(
                                      onTap: () {
                                        Clipboard.setData(
                                          ClipboardData(text: cleanAnswer),
                                        );
                                        HapticUtils.selection();
                                        Get.snackbar(
                                          'Copied',
                                          'Response copied to clipboard',
                                          snackPosition: SnackPosition.BOTTOM,
                                          duration: const Duration(
                                            seconds: 2,
                                          ),
                                        );
                                      },
                                      borderRadius: BorderRadius.circular(8),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        child: Icon(
                                          Icons.copy_rounded,
                                          size: 14,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Divider(
                                height: 16,
                                thickness: 0.7,
                                color: borderColor.withValues(alpha: 0.65),
                              ),
                              if (isError)
                                SelectableText(
                                  cleanAnswer,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.45,
                                    color: scheme.onSurface,
                                  ),
                                )
                              else
                                _CopilotResponseBody(
                                  rawContent: rawAnswer,
                                  pureDark: pureDark,
                                  borderColor: borderColor,
                                ),
                              if (isError &&
                                  (m['retry_query'] ?? '')
                                      .toString()
                                      .isNotEmpty) ...[
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _sending
                                      ? null
                                      : () => unawaited(
                                          _sendQuery(
                                            m['retry_query'].toString(),
                                          ),
                                        ),
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 15,
                                  ),
                                  label: const Text('Retry'),
                                ),
                              ],
                              if (!isError && citations.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: citations.map((c) {
                                    return ActionChip(
                                      visualDensity: VisualDensity.compact,
                                      backgroundColor: pureDark
                                          ? AppTheme.pureDarkSurfaceColor
                                          : scheme.surfaceContainerHighest
                                                .withValues(alpha: 0.5),
                                      side: BorderSide(color: borderColor),
                                      avatar: Icon(
                                        Icons.open_in_new_rounded,
                                        size: 13,
                                        color: scheme.primary,
                                      ),
                                      label: Text(
                                        (c['label'] ?? 'Open').toString(),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      onPressed: () => _navigateCitation(
                                        c['route']?.toString(),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                color: appBarColor,
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => unawaited(_sendQuery()),
                      decoration: InputDecoration(
                        hintText: _auth.isPatient
                            ? 'Ask about visits, prescriptions, or bills...'
                            : 'Ask /today, /dues, UHID-..., or clinic insights...',
                        isDense: true,
                        filled: true,
                        fillColor: cardColor,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _sending ? null : () => unawaited(_sendQuery()),
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: const Text('Ask'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CopilotSessionsSheet extends StatefulWidget {
  const _CopilotSessionsSheet({
    required this.sessions,
    required this.activeSessionId,
    required this.isPureDark,
    required this.formatProviderLabel,
    required this.formatSessionTimestamp,
    required this.onRefresh,
    required this.onNewChat,
    required this.onSelectSession,
  });

  final List<Map<String, dynamic>> sessions;
  final int? activeSessionId;
  final bool Function(BuildContext) isPureDark;
  final String Function(dynamic) formatProviderLabel;
  final String Function(Map<String, dynamic>) formatSessionTimestamp;
  final Future<List<Map<String, dynamic>>> Function() onRefresh;
  final VoidCallback onNewChat;
  final void Function(int sid, String title) onSelectSession;

  @override
  State<_CopilotSessionsSheet> createState() => _CopilotSessionsSheetState();
}

class _CopilotSessionsSheetState extends State<_CopilotSessionsSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  late List<Map<String, dynamic>> _sessions;
  String _query = '';
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _sessions = widget.sessions;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = widget.isPureDark(context);
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : isDark
        ? AppTheme.darkThemeSurfaceColor
        : AppTheme.lightThemeSurfaceColor;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;

    final filtered = _sessions.where((s) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      final title = (s['title'] ?? '').toString().toLowerCase();
      final provider = widget
          .formatProviderLabel(s['last_provider_used'])
          .toLowerCase();
      return title.contains(q) || provider.contains(q);
    }).toList();

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: _sessions.isEmpty ? 0.45 : 0.72,
        minChildSize: 0.35,
        maxChildSize: 0.92,
        builder: (_, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.history_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Conversation History',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _sessions.isEmpty
                              ? 'Start a new conversation below'
                              : '${_sessions.length} saved ${_sessions.length == 1 ? 'conversation' : 'conversations'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh history',
                    onPressed: _refreshing
                        ? null
                        : () async {
                            HapticUtils.light();
                            setState(() => _refreshing = true);
                            final updated = await widget.onRefresh();
                            if (mounted) {
                              setState(() {
                                _sessions = updated;
                                _refreshing = false;
                              });
                            }
                          },
                    icon: _refreshing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded, size: 20),
                  ),
                  const SizedBox(width: 4),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onNewChat();
                    },
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('New Chat'),
                  ),
                ],
              ),
            ),
            if (_sessions.length > 3)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: HospitalSearchField(
                        controller: _searchCtrl,
                        hintText: 'Search past conversations...',
                        onChanged: (v) => setState(() => _query = v.trim()),
                      ),
                    ),
                    if (_query.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ],
                  ],
                ),
              ),
            Divider(height: 1, color: borderColor.withValues(alpha: 0.7)),
            Expanded(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: HospitalEmptyState(
                        icon: _query.isNotEmpty
                            ? Icons.search_off_rounded
                            : Icons.forum_outlined,
                        title: _query.isNotEmpty
                            ? 'No matching conversations'
                            : 'No saved conversations yet',
                        subtitle: _query.isNotEmpty
                            ? 'Try a different keyword or clear the search filter.'
                            : 'Ask a question or pick a quick prompt to save your first session.',
                        action: _query.isNotEmpty
                            ? OutlinedButton.icon(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(
                                  Icons.filter_alt_off_rounded,
                                  size: 16,
                                ),
                                label: const Text('Clear Search'),
                              )
                            : FilledButton.icon(
                                onPressed: () {
                                  Navigator.pop(context);
                                  widget.onNewChat();
                                },
                                icon: const Icon(
                                  Icons.add_comment_rounded,
                                  size: 17,
                                ),
                                label: const Text('Start Conversation'),
                              ),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, idx) {
                        final s = filtered[idx];
                        final sid =
                            int.tryParse(s['id']?.toString() ?? '') ?? 0;
                        final title = (s['title'] ?? 'Co-Pilot Session')
                            .toString()
                            .trim();
                        final providerLabel = widget.formatProviderLabel(
                          s['last_provider_used'],
                        );
                        final timestamp = widget.formatSessionTimestamp(s);
                        final msgCount =
                            s['message_count'] ?? s['messages_count'];
                        final isActive =
                            sid > 0 && sid == widget.activeSessionId;

                        return Material(
                          color: isActive
                              ? Color.alphaBlend(
                                  scheme.primary.withValues(
                                    alpha: pureDark ? 0.16 : 0.08,
                                  ),
                                  cardColor,
                                )
                              : cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isActive
                                  ? scheme.primary.withValues(alpha: 0.65)
                                  : borderColor,
                              width: isActive ? 1.5 : 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              HapticUtils.selection();
                              Navigator.pop(context);
                              if (sid > 0) widget.onSelectSession(sid, title);
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(13),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: (isActive
                                              ? scheme.primary
                                              : scheme.secondary)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      isActive
                                          ? Icons.chat_bubble_rounded
                                          : Icons.chat_bubble_outline_rounded,
                                      size: 18,
                                      color: isActive
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                title.isNotEmpty
                                                    ? title
                                                    : 'Co-Pilot Session',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ),
                                            if (isActive) ...[
                                              const SizedBox(width: 8),
                                              const HospitalStatusBadge(
                                                label: 'ACTIVE',
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          [
                                            providerLabel,
                                            if (msgCount != null)
                                              '$msgCount msgs',
                                            if (timestamp.isNotEmpty) timestamp,
                                          ].join(' • '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                                fontSize: 11.5,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClinicalIntakeSheet extends StatefulWidget {
  const _ClinicalIntakeSheet({
    required this.api,
    required this.isPureDark,
    required this.onContinueInChat,
  });

  final ApiServices api;
  final bool Function(BuildContext) isPureDark;
  final void Function(String complaint) onContinueInChat;

  @override
  State<_ClinicalIntakeSheet> createState() => _ClinicalIntakeSheetState();
}

class _ClinicalIntakeSheetState extends State<_ClinicalIntakeSheet> {
  final TextEditingController _ccCtrl = TextEditingController();
  Map<String, dynamic>? _extracted;
  List<Map<String, dynamic>> _diffs = [];
  String? _errorMsg;
  bool _busy = false;

  @override
  void dispose() {
    _ccCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pureDark = widget.isPureDark(context);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final cardColor = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: 0.45);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.medical_information_rounded,
                    color: scheme.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Clinical Intake & Differential Dx',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Extract symptoms & suggest ICD-10 / CDT codes',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _ccCtrl,
              maxLines: 3,
              minLines: 2,
              decoration: hospitalFormDecoration(
                context,
                labelText: 'Chief complaint & symptoms',
                hintText:
                    'e.g., Throbbing lower right molar pain for 3 days with mild swelling',
                prefixIcon: Icons.notes_rounded,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      final text = _ccCtrl.text.trim();
                      if (text.isEmpty) return;
                      setState(() {
                        _busy = true;
                        _errorMsg = null;
                      });
                      try {
                        final extRes = await widget.api.post(
                          ApiEndpoints.clinicalAiExtractComplaint,
                          data: {'chief_complaint': text},
                        );
                        final dxRes = await widget.api.post(
                          ApiEndpoints.clinicalAiDifferentialDx,
                          data: {'chief_complaint': text},
                        );
                        if (!mounted) return;
                        setState(() {
                          if (extRes.data is Map &&
                              extRes.data['data'] is Map) {
                            _extracted = Map<String, dynamic>.from(
                              extRes.data['data'] as Map,
                            );
                          }
                          if (dxRes.data is Map &&
                              dxRes.data['data'] is Map &&
                              dxRes.data['data']['differentials'] is List) {
                            _diffs =
                                (dxRes.data['data']['differentials'] as List)
                                    .whereType<Map>()
                                    .map(Map<String, dynamic>.from)
                                    .toList();
                          }
                        });
                      } catch (_) {
                        if (mounted) {
                          setState(
                            () => _errorMsg =
                                'Unable to analyze symptoms right now. Please try again.',
                          );
                        }
                      } finally {
                        if (mounted) setState(() => _busy = false);
                      }
                    },
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(
                _busy
                    ? 'Analyzing Symptoms...'
                    : 'Extract & Suggest ICD-10 / CDT',
              ),
            ),
            if (_errorMsg != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorMsg!,
                style: TextStyle(color: scheme.error, fontSize: 12),
              ),
            ],
            if (_extracted != null) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _IntakePill(
                    label: 'Pain: ${_extracted!['pain_score'] ?? '—'}/10',
                    color: AppTheme.warningColor,
                  ),
                  _IntakePill(
                    label: 'Duration: ${_extracted!['duration'] ?? '—'}',
                    color: scheme.primary,
                  ),
                  _IntakePill(
                    label: 'Urgency: ${_extracted!['urgency'] ?? '—'}',
                    color: AppTheme.errorColor,
                  ),
                ],
              ),
            ],
            if (_diffs.isNotEmpty) ...[
              const SizedBox(height: 14),
              ..._diffs.map(
                (d) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if ((d['icd10'] ?? '').toString().isNotEmpty)
                            HospitalStatusBadge(label: d['icd10'].toString()),
                          if ((d['cdt'] ?? '').toString().isNotEmpty)
                            HospitalStatusBadge(label: d['cdt'].toString()),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        (d['diagnosis'] ?? 'Differential').toString(),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if ((d['suggested_plan'] ?? '')
                          .toString()
                          .trim()
                          .isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          d['suggested_plan'].toString(),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              OutlinedButton.icon(
                onPressed: () {
                  final cc = _ccCtrl.text.trim();
                  Navigator.pop(context);
                  if (cc.isNotEmpty) widget.onContinueInChat(cc);
                },
                icon: const Icon(Icons.send_rounded, size: 16),
                label: const Text('Continue in Co-Pilot Chat'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CopilotResponseBody extends StatelessWidget {
  const _CopilotResponseBody({
    required this.rawContent,
    required this.pureDark,
    required this.borderColor,
  });

  final String rawContent;
  final bool pureDark;
  final Color borderColor;

  static final RegExp _headingRx = RegExp(r'^#{1,6}\s+(.+)$');
  static final RegExp _bulletRx = RegExp(r'^(?:[-*]|\u2022)\s+(.+)$');
  static final RegExp _numberedRx = RegExp(r'^(\d+)\.\s+(.+)$');
  static final RegExp _boldKvRx = RegExp(r'^\*\*([^*:]{2,34}):\*\*\s*(.+)$');
  static final RegExp _plainKvRx = RegExp(
    r'^([A-Za-z][A-Za-z0-9 /&()-]{1,28}):\s+(.+)$',
  );
  static final RegExp _ruleRx = RegExp(r'^([-*_])\1{2,}$');

  List<_RespBlock> _parseBlocks(String source) {
    final text = source.replaceAll('\r\n', '\n').trim();
    if (text.isEmpty) return const [];

    final lines = text.split('\n');
    final blocks = <_RespBlock>[];
    var i = 0;

    MapEntry<String, String>? matchKeyValue(String rawLine) {
      var trimmed = rawLine.trim();
      final bm = _bulletRx.firstMatch(trimmed);
      if (bm != null) {
        trimmed = bm.group(1)!.trim();
      }
      final boldMatch = _boldKvRx.firstMatch(trimmed);
      if (boldMatch != null) {
        return MapEntry(
          boldMatch.group(1)!.trim(),
          boldMatch.group(2)!.trim(),
        );
      }
      if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
        final plainMatch = _plainKvRx.firstMatch(trimmed);
        if (plainMatch != null) {
          final key = plainMatch.group(1)!.trim();
          final lowerKey = key.toLowerCase();
          if (lowerKey != 'note' &&
              lowerKey != 'warning' &&
              lowerKey != 'tip' &&
              lowerKey != 'alert') {
            return MapEntry(key, plainMatch.group(2)!.trim());
          }
        }
      }
      return null;
    }

    bool isTableLine(String line) {
      final t = line.trim();
      return t.startsWith('|') && t.contains('|', 1);
    }

    bool isTableSeparator(String line) {
      final t = line.trim();
      return RegExp(r'^\|?[\s:|-]+\|[\s:|-]*$').hasMatch(t) && t.contains('-');
    }

    List<String> splitTableCells(String line) {
      var t = line.trim();
      if (t.startsWith('|')) t = t.substring(1);
      if (t.endsWith('|')) t = t.substring(0, t.length - 1);
      return t.split('|').map((c) => c.trim()).toList();
    }

    while (i < lines.length) {
      final line = lines[i].trim();
      if (line.isEmpty) {
        i++;
        continue;
      }

      if (_ruleRx.hasMatch(line)) {
        blocks.add(const _RespBlock.divider());
        i++;
        continue;
      }

      final headingMatch = _headingRx.firstMatch(line);
      if (headingMatch != null) {
        blocks.add(_RespBlock.heading(headingMatch.group(1)!.trim()));
        i++;
        continue;
      }

      // Markdown Table
      if (isTableLine(line) &&
          i + 1 < lines.length &&
          isTableSeparator(lines[i + 1])) {
        final headers = splitTableCells(line);
        i += 2;
        final rows = <List<String>>[];
        while (i < lines.length && isTableLine(lines[i])) {
          rows.add(splitTableCells(lines[i]));
          i++;
        }
        blocks.add(_RespBlock.table(headers: headers, rows: rows));
        continue;
      }

      // Callout / Blockquote
      if (line.startsWith('>') ||
          RegExp(
            '^(?:Note|Warning|Tip|Alert):',
            caseSensitive: false,
          ).hasMatch(line)) {
        final clean = line
            .replaceFirst(RegExp(r'^>\s*'), '')
            .replaceAll('**', '')
            .trim();
        final isWarn = RegExp(
          'warning|alert|urgent|overdue',
          caseSensitive: false,
        ).hasMatch(clean);
        blocks.add(_RespBlock.callout(clean, isWarning: isWarn));
        i++;
        continue;
      }

      // Group 2+ consecutive Key-Value lines into a clean summary metric box
      final firstKv = matchKeyValue(line);
      if (firstKv != null) {
        final kvItems = <MapEntry<String, String>>[firstKv];
        var j = i + 1;
        while (j < lines.length) {
          final nextLine = lines[j].trim();
          if (nextLine.isEmpty) break;
          final nextKv = matchKeyValue(nextLine);
          if (nextKv == null) break;
          kvItems.add(nextKv);
          j++;
        }
        if (kvItems.length >= 2) {
          blocks.add(_RespBlock.metrics(kvItems));
          i = j;
          continue;
        }
      }

      final numMatch = _numberedRx.firstMatch(line);
      if (numMatch != null) {
        blocks.add(
          _RespBlock.numbered(numMatch.group(1)!, numMatch.group(2)!.trim()),
        );
        i++;
        continue;
      }

      final bulletMatch = _bulletRx.firstMatch(line);
      if (bulletMatch != null) {
        blocks.add(_RespBlock.bullet(bulletMatch.group(1)!.trim()));
        i++;
        continue;
      }

      blocks.add(_RespBlock.paragraph(line));
      i++;
    }

    return blocks;
  }

  List<InlineSpan> _buildInlineSpans(
    String input,
    BuildContext context,
    TextStyle baseStyle,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final tokenRx = RegExp(
      r'(\*\*[^*]+\*\*|`[^`]+`|₹[\d,]+(?:\.\d+)?|UHID-[A-Za-z0-9-]+)',
    );
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final m in tokenRx.allMatches(input)) {
      if (m.start > cursor) {
        spans.add(
          TextSpan(text: input.substring(cursor, m.start), style: baseStyle),
        );
      }
      final tok = m.group(0)!;
      if (tok.startsWith('**') && tok.endsWith('**') && tok.length > 4) {
        spans.add(
          TextSpan(
            text: tok.substring(2, tok.length - 2),
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
        );
      } else if (tok.startsWith('`') && tok.endsWith('`') && tok.length > 2) {
        spans.add(
          TextSpan(
            text: tok.substring(1, tok.length - 1),
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
          ),
        );
      } else if (tok.startsWith('₹')) {
        spans.add(
          TextSpan(
            text: tok,
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w800,
              color: AppTheme.successColor,
            ),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: tok,
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
          ),
        );
      }
      cursor = m.end;
    }

    if (cursor < input.length) {
      spans.add(TextSpan(text: input.substring(cursor), style: baseStyle));
    }

    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final blocks = _parseBlocks(rawContent);
    final baseStyle = TextStyle(
      fontSize: 13.5,
      height: 1.45,
      color: scheme.onSurface,
    );

    if (blocks.isEmpty) {
      return Text(
        'No details available.',
        style: baseStyle.copyWith(
          color: scheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      );
    }

    final nestedBg = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : scheme.surfaceContainerHighest.withValues(alpha: 0.45);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var idx = 0; idx < blocks.length; idx++) ...[
          if (blocks[idx].kind == _BlockKind.divider)
            Divider(height: 14, thickness: 0.8, color: borderColor)
          else if (blocks[idx].kind == _BlockKind.heading)
            Padding(
              padding: EdgeInsets.only(top: idx == 0 ? 0 : 8, bottom: 6),
              child: Row(
                children: [
                  Container(
                    width: 3.5,
                    height: 15,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      blocks[idx].text.replaceAll('**', ''),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (blocks[idx].kind == _BlockKind.metrics)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: nestedBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor.withValues(alpha: 0.85)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var k = 0; k < blocks[idx].kvItems.length; k++) ...[
                    Text(
                      blocks[idx].kvItems[k].key,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    SelectableText.rich(
                      TextSpan(
                        children: _buildInlineSpans(
                          blocks[idx].kvItems[k].value,
                          context,
                          baseStyle.copyWith(fontSize: 13),
                        ),
                      ),
                    ),
                    if (k < blocks[idx].kvItems.length - 1)
                      Divider(
                        height: 14,
                        thickness: 0.6,
                        color: borderColor.withValues(alpha: 0.55),
                      ),
                  ],
                ],
              ),
            )
          else if (blocks[idx].kind == _BlockKind.table)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: nestedBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor.withValues(alpha: 0.85)),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 36,
                  dataRowMinHeight: 34,
                  dataRowMaxHeight: 48,
                  horizontalMargin: 12,
                  columnSpacing: 16,
                  headingRowColor: WidgetStatePropertyAll(
                    scheme.primary.withValues(alpha: pureDark ? 0.16 : 0.1),
                  ),
                  columns: [
                    for (final h in blocks[idx].tableHeaders)
                      DataColumn(
                        label: Text(
                          h.replaceAll('**', ''),
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                  ],
                  rows: [
                    for (final row in blocks[idx].tableRows)
                      DataRow(
                        cells: [
                          for (
                            var c = 0;
                            c < blocks[idx].tableHeaders.length;
                            c++
                          )
                            DataCell(
                              Text.rich(
                                TextSpan(
                                  children: _buildInlineSpans(
                                    c < row.length ? row[c] : '—',
                                    context,
                                    baseStyle.copyWith(fontSize: 12),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            )
          else if (blocks[idx].kind == _BlockKind.callout)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color:
                    (blocks[idx].isWarning
                            ? AppTheme.warningColor
                            : scheme.primary)
                        .withValues(alpha: pureDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border(
                  left: BorderSide(
                    color: blocks[idx].isWarning
                        ? AppTheme.warningColor
                        : scheme.primary,
                    width: 3,
                  ),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    blocks[idx].isWarning
                        ? Icons.warning_amber_rounded
                        : Icons.info_outline_rounded,
                    size: 16,
                    color: blocks[idx].isWarning
                        ? AppTheme.warningColor
                        : scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: _buildInlineSpans(
                          blocks[idx].text,
                          context,
                          baseStyle.copyWith(fontSize: 12.5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (blocks[idx].kind == _BlockKind.numbered)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        blocks[idx].orderLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SelectableText.rich(
                      TextSpan(
                        children: _buildInlineSpans(
                          blocks[idx].text,
                          context,
                          baseStyle,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (blocks[idx].kind == _BlockKind.bullet)
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: SelectableText.rich(
                      TextSpan(
                        children: _buildInlineSpans(
                          blocks[idx].text,
                          context,
                          baseStyle,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: EdgeInsets.only(bottom: idx == blocks.length - 1 ? 0 : 6),
              child: SelectableText.rich(
                TextSpan(
                  children: _buildInlineSpans(
                    blocks[idx].text,
                    context,
                    baseStyle,
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

enum _BlockKind {
  heading,
  paragraph,
  bullet,
  numbered,
  metrics,
  table,
  callout,
  divider,
}

class _RespBlock {
  const _RespBlock._({
    required this.kind,
    this.text = '',
    this.orderLabel = '',
    this.kvItems = const [],
    this.tableHeaders = const [],
    this.tableRows = const [],
    this.isWarning = false,
  });

  const _RespBlock.heading(String t)
    : this._(kind: _BlockKind.heading, text: t);
  const _RespBlock.paragraph(String t)
    : this._(kind: _BlockKind.paragraph, text: t);
  const _RespBlock.bullet(String t)
    : this._(kind: _BlockKind.bullet, text: t);
  const _RespBlock.numbered(String n, String t)
    : this._(kind: _BlockKind.numbered, orderLabel: n, text: t);
  const _RespBlock.metrics(List<MapEntry<String, String>> items)
    : this._(kind: _BlockKind.metrics, kvItems: items);
  const _RespBlock.table({
    required List<String> headers,
    required List<List<String>> rows,
  }) : this._(
         kind: _BlockKind.table,
         tableHeaders: headers,
         tableRows: rows,
       );
  const _RespBlock.callout(String t, {bool isWarning = false})
    : this._(kind: _BlockKind.callout, text: t, isWarning: isWarning);
  const _RespBlock.divider() : this._(kind: _BlockKind.divider);

  final _BlockKind kind;
  final String text;
  final String orderLabel;
  final List<MapEntry<String, String>> kvItems;
  final List<String> tableHeaders;
  final List<List<String>> tableRows;
  final bool isWarning;
}

class _IntakePill extends StatelessWidget {
  const _IntakePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
