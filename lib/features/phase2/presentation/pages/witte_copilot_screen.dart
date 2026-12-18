import 'dart:async' show unawaited;

import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/controllers/theme_controller.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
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
  bool _sending = false;
  int? _activeSessionId;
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

  Future<void> _sendQuery([String? overrideText]) async {
    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty || _sending) return;

    if (overrideText == null) {
      _inputCtrl.clear();
    }
    HapticUtils.light();

    setState(() {
      _sending = true;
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
          'content': 'Unable to analyze query right now.',
          'provider_used': 'error',
        });
      }
    } catch (_) {
      _messages.add({
        'sender': 'assistant',
        'content': 'Network error reaching AI Clinical Co-Pilot.',
        'provider_used': 'error',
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

  Future<void> _loadSession(int sessionId) async {
    final data = await _safeGetWithRetry(
      '${ApiEndpoints.copilotSessions}/$sessionId',
    );
    if (data is Map && data['status'] == true && mounted) {
      setState(() {
        _activeSessionId = sessionId;
        _messages = ((data['messages'] as List?) ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      });
      _scrollToBottom();
    }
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

  void _openSessionsSheet() {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Recent Co-Pilot Sessions',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      setState(() {
                        _activeSessionId = null;
                        _messages = [];
                      });
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New Chat'),
                  ),
                ],
              ),
            ),
            if (_sessions.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No recent Co-Pilot sessions yet.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _sessions.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, idx) {
                    final s = _sessions[idx];
                    final sid = int.tryParse(s['id']?.toString() ?? '') ?? 0;
                    return ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 18,
                      ),
                      title: Text(
                        (s['title'] ?? 'Session').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        (s['last_provider_used'] ?? '')
                                .toString()
                                .trim()
                                .isNotEmpty
                            ? (s['last_provider_used'] == 'local-deterministic'
                                  ? 'Standard Assistant'
                                  : s['last_provider_used'].toString())
                            : 'Standard Assistant',
                      ),
                      selected: sid == _activeSessionId,
                      onTap: () {
                        Navigator.pop(ctx);
                        if (sid > 0) unawaited(_loadSession(sid));
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openClinicalIntakeSheet() {
    final ccCtrl = TextEditingController();
    Map<String, dynamic>? extracted;
    List<Map<String, dynamic>> diffs = [];
    bool busy = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'AI Chief Complaint & CDT/ICD-10 Differential Dx',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ccCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Chief complaint / symptoms',
                  hintText: 'e.g., Severe throbbing molar pain for 3 days with swelling',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        final text = ccCtrl.text.trim();
                        if (text.isEmpty) return;
                        setSheet(() => busy = true);
                        try {
                          final extRes = await _api.post(
                            ApiEndpoints.clinicalAiExtractComplaint,
                            data: {'chief_complaint': text},
                          );
                          final dxRes = await _api.post(
                            ApiEndpoints.clinicalAiDifferentialDx,
                            data: {'chief_complaint': text},
                          );
                          setSheet(() {
                            if (extRes.data is Map && extRes.data['data'] is Map) {
                              extracted = Map<String, dynamic>.from(
                                extRes.data['data'] as Map,
                              );
                            }
                            if (dxRes.data is Map &&
                                dxRes.data['data'] is Map &&
                                dxRes.data['data']['differentials'] is List) {
                              diffs = (dxRes.data['data']['differentials'] as List)
                                  .whereType<Map>()
                                  .map(Map<String, dynamic>.from)
                                  .toList();
                            }
                          });
                        } finally {
                          setSheet(() => busy = false);
                        }
                      },
                child: Text(busy ? 'Analyzing...' : 'Extract & Suggest ICD-10 / CDT'),
              ),
              if (extracted != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Pain: ${extracted!['pain_score']}/10 • Duration: ${extracted!['duration']} • Urgency: ${extracted!['urgency']}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
              ],
              ...diffs.map(
                (d) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${d['icd10']} • ${d['cdt']} — ${d['diagnosis']}'),
                  subtitle: Text('${d['suggested_plan'] ?? ''}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pureDark =
        (Get.isRegistered<ThemeController>() &&
            Get.find<ThemeController>().isPureDark) ||
        Theme.of(context).scaffoldBackgroundColor ==
            AppTheme.pureDarkBackgroundColor;
    final cardColor = pureDark ? AppTheme.pureDarkSurfaceColor : scheme.surface;
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : scheme.outlineVariant;
    final isByok =
        _aiConfig['ai_mode'] == 'byok_hybrid' &&
        (_aiConfig['provider'] ?? 'none') != 'none';
    final canOpenScanner = !_auth.isPatient && !_auth.isSuperAdmin;

    return Scaffold(
      drawer: RoleBasedDrawer.forScreen(context),
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: cardColor,
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _auth.isPatient ? 'AI Care Assistant' : 'AI Clinical Co-Pilot',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Text(
              isByok
                  ? (_auth.isPatient
                        ? 'Smart Care Assistant'
                        : 'AI-Assisted Clinical Support')
                  : (_auth.isPatient
                        ? 'Patient Care Assistant'
                        : 'Standard Clinical Assistant'),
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
              _openSessionsSheet();
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          // Slash commands strip
          Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
            ),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _commands.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, idx) {
                final cmd = _commands[idx];
                return Center(
                  child: ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      (cmd['command'] ?? '').toString(),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: _sending
                        ? null
                        : () => unawaited(
                            _sendQuery((cmd['command'] ?? '').toString()),
                          ),
                  ),
                );
              },
            ),
          ),

          Expanded(
            child: _loadingMeta && _messages.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(
                            alpha: pureDark ? 0.14 : 0.08,
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: scheme.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _auth.isPatient
                                      ? Icons.auto_awesome_rounded
                                      : Icons.verified_user_rounded,
                                  size: 19,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _auth.isPatient
                                        ? 'Your Private Care Assistant'
                                        : 'Zero-AI Clinical Telemetry',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _auth.isPatient
                                  ? 'Tap any quick action below or ask in plain English about your upcoming visits, prescriptions, or pending payments.'
                                  : 'Tap any command below or ask in plain English (e.g., "pending dues", "weekly summary", or "UHID-2026-12-0004"). Works 100% locally with no external AI access.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._commands
                          .take(6)
                          .map(
                            (cmd) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Material(
                                color: cardColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(color: borderColor),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: ListTile(
                                  dense: true,
                                  title: Text(
                                    '${cmd['command']} — ${cmd['label']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  subtitle: Text(
                                    (cmd['description'] ?? '').toString(),
                                    style: const TextStyle(fontSize: 12),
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
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Analyzing clinic telemetry...',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        );
                      }
                      final m = _messages[idx];
                      final isUser = m['sender'] == 'user';
                      final citations = ((m['citations'] as List?) ?? const [])
                          .whereType<Map>()
                          .map(Map<String, dynamic>.from)
                          .toList();

                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.88,
                          ),
                          decoration: BoxDecoration(
                            color: isUser
                                ? scheme.primary
                                : scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SelectableText(
                                (m['content'] ?? '')
                                    .toString()
                                    .replaceAll('### ', '')
                                    .replaceAll('**', ''),
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: isUser
                                      ? scheme.onPrimary
                                      : scheme.onSurface,
                                ),
                              ),
                              if (!isUser && citations.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: citations.map((c) {
                                    return ActionChip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: const Icon(
                                        Icons.open_in_new_rounded,
                                        size: 13,
                                      ),
                                      label: Text(
                                        (c['label'] ?? 'Open').toString(),
                                        style: const TextStyle(fontSize: 11),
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
                color: scheme.surface,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => unawaited(_sendQuery()),
                      decoration: InputDecoration(
                        hintText:
                            'Ask /today, /dues, UHID-..., or clinical metrics',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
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
