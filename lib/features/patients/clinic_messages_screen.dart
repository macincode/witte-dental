import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/dio_service.dart';
import '../auth/presentation/controllers/auth_controller.dart';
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
    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        leadingWidth: AppLogoDrawerButton.barLeadingWidth,
        titleSpacing: AppLogoDrawerButton.barTitleSpacing,
        leading: AppLogoDrawerButton.auto(context),
        title: Text(_isPatient ? 'Clinic Direct Chat' : 'Patient Inbox'),
        actions: [
          if (!_isPatient)
            DropdownButton<String>(
              value: _channel,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(value: 'in_app', child: Text('In-App')),
                DropdownMenuItem(value: 'whatsapp', child: Text('WhatsApp')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _channel = v);
              },
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadThreads,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (!_isPatient && _threads.isNotEmpty)
                  SizedBox(
                    height: 56,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      itemCount: _threads.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final t = _threads[idx];
                        final selected =
                            _activeThread?['patient_id'] == t['patient_id'];
                        return ChoiceChip(
                          label: Text('${t['patient_name']}'),
                          selected: selected,
                          onSelected: (_) {
                            setState(() => _activeThread = t);
                            _loadMessages(t['patient_id']);
                          },
                        );
                      },
                    ),
                  ),
                Expanded(
                  child: _messages.isEmpty
                      ? const Center(
                          child: Text('No encrypted messages yet.'),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: _messages.length,
                          itemBuilder: (_, idx) {
                            final m = _messages[idx];
                            final mine = _isPatient
                                ? m['sender_type'] == 'patient'
                                : m['sender_type'] != 'patient';
                            return Align(
                              alignment: mine
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: mine
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(
                                          context,
                                        ).colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${m['sender_name'] ?? ''} • ${m['channel'] ?? 'in_app'}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: mine
                                            ? Colors.white70
                                            : Colors.grey,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${m['body'] ?? ''}',
                                      style: TextStyle(
                                        color: mine ? Colors.white : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _msgCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Write an encrypted message...',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _sending ? null : _send,
                          child: const Icon(Icons.send_rounded, size: 18),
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
