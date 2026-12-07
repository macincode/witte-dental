import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/dio_service.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../shared/widgets/role_based_drawer.dart';

class ClinicalOpsScreen extends StatefulWidget {
  const ClinicalOpsScreen({super.key, required this.module});

  /// Must be one of: 'lab_cases', 'sterilization_logs', 'audit_logs'
  final String module;

  @override
  State<ClinicalOpsScreen> createState() => _ClinicalOpsScreenState();
}

class _ClinicalOpsScreenState extends State<ClinicalOpsScreen> {
  final ApiServices _api = Get.find<ApiServices>();
  final AuthController _auth = Get.find<AuthController>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _records = [];
  String _searchQuery = '';

  String get _title {
    switch (widget.module) {
      case 'lab_cases':
        return 'Lab Cases';
      case 'sterilization_logs':
        return 'Sterilization Logs';
      case 'audit_logs':
        return 'Audit Logs';
      default:
        return 'Clinical Operations';
    }
  }

  bool get _canMutate {
    if (widget.module == 'audit_logs') return false;
    if (widget.module == 'lab_cases') {
      return _auth.hasAccess(
        [
          AppConstants.roleIdSuperAdmin,
          AppConstants.roleIdAdmin,
          AppConstants.roleIdDoctor,
          AppConstants.roleIdStaff,
        ],
        staffCategories: [
          AppConstants.staffCategoryAdmin,
          AppConstants.staffCategoryClinicalAssistant,
          AppConstants.staffCategoryLaboratory,
        ],
      );
    }
    if (widget.module == 'sterilization_logs') {
      return _auth.hasAccess(
        [
          AppConstants.roleIdSuperAdmin,
          AppConstants.roleIdAdmin,
          AppConstants.roleIdDoctor,
          AppConstants.roleIdStaff,
        ],
        staffCategories: [
          AppConstants.staffCategoryAdmin,
          AppConstants.staffCategoryClinicalAssistant,
          AppConstants.staffCategoryLaboratory,
          AppConstants.staffCategoryRadiology,
        ],
      );
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  Future<void> _loadRecords() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await _api.get(
        '${ApiEndpoints.clinicalOpsBase}/${widget.module}',
      );
      final body = response.data;
      if (response.statusCode == 403) {
        setState(() {
          _error = ApiServices.extractErrorMessage(
            body,
            fallback: 'You are not authorized to view $_title.',
          );
        });
        return;
      }

      List<dynamic> raw = [];
      if (body is Map && body['data'] is List) {
        raw = body['data'] as List;
      } else if (body is List) {
        raw = body;
      }

      if (mounted) {
        setState(() {
          _records = raw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to load $_title: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openRecordEditor([Map<String, dynamic>? existing]) async {
    if (!_canMutate) return;

    final isLab = widget.module == 'lab_cases';
    final primaryCtrl = TextEditingController(
      text: isLab
          ? (existing?['patientName'] ?? existing?['title'] ?? '').toString()
          : (existing?['cycleNumber'] ?? existing?['autoclaveUnit'] ?? '')
                .toString(),
    );
    final secondaryCtrl = TextEditingController(
      text: isLab
          ? (existing?['labName'] ?? existing?['caseType'] ?? '').toString()
          : (existing?['operatorName'] ?? existing?['batchNumber'] ?? '')
                .toString(),
    );
    final notesCtrl = TextEditingController(
      text: (existing?['notes'] ?? existing?['details'] ?? '').toString(),
    );
    String status = (existing?['status'] ?? (isLab ? 'Pending' : 'Passed'))
        .toString();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                20,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    existing == null ? 'New $_title Entry' : 'Update Entry',
                    style: Theme.of(ctx).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: primaryCtrl,
                    decoration: InputDecoration(
                      labelText: isLab ? 'Patient Name *' : 'Cycle / Unit ID *',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: secondaryCtrl,
                    decoration: InputDecoration(
                      labelText: isLab ? 'Lab / Case Type' : 'Operator Name',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: status,
                    decoration: const InputDecoration(
                      labelText: 'Status',
                      border: OutlineInputBorder(),
                    ),
                    items:
                        (isLab
                                ? ['Pending', 'In Lab', 'Received', 'Completed']
                                : ['Passed', 'In Progress', 'Failed'])
                            .map(
                              (s) => DropdownMenuItem(value: s, child: Text(s)),
                            )
                            .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => status = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notes / Details',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () async {
                      if (primaryCtrl.text.trim().isEmpty) {
                        Get.snackbar(
                          'Validation',
                          'Please fill the required field.',
                          snackPosition: SnackPosition.BOTTOM,
                        );
                        return;
                      }
                      final payload = <String, dynamic>{
                        ...?existing,
                        if (isLab) ...{
                          'patientName': primaryCtrl.text.trim(),
                          'caseType': secondaryCtrl.text.trim(),
                        } else ...{
                          'cycleNumber': primaryCtrl.text.trim(),
                          'operatorName': secondaryCtrl.text.trim(),
                        },
                        'status': status,
                        'notes': notesCtrl.text.trim(),
                      };

                      final url = existing == null
                          ? '${ApiEndpoints.clinicalOpsBase}/${widget.module}'
                          : '${ApiEndpoints.clinicalOpsBase}/${widget.module}/${existing['id']}';
                      final res = existing == null
                          ? await _api.post(url, data: payload)
                          : await _api.put(url, data: payload);

                      if (res.statusCode != null && res.statusCode! < 300) {
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } else {
                        Get.snackbar(
                          'Error',
                          ApiServices.extractErrorMessage(res.data),
                          snackPosition: SnackPosition.BOTTOM,
                        );
                      }
                    },
                    child: Text(existing == null ? 'Save' : 'Update'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      await _loadRecords();
    }
  }

  Future<void> _deleteRecord(Map<String, dynamic> record) async {
    final id = record['id']?.toString();
    if (id == null || !_canMutate) return;

    final confirm = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Delete Record?'),
        content: const Text('Are you sure you want to delete this record?'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final response = await _api.delete(
        '${ApiEndpoints.clinicalOpsBase}/${widget.module}/$id',
      );
      if (response.statusCode != null && response.statusCode! < 300) {
        await _loadRecords();
      } else {
        Get.snackbar(
          'Error',
          ApiServices.extractErrorMessage(response.data),
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Delete failed: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  List<Map<String, dynamic>> get _filteredRecords {
    if (_searchQuery.trim().isEmpty) return _records;
    final q = _searchQuery.trim().toLowerCase();
    return _records
        .where((r) => r.values.any((v) => '$v'.toLowerCase().contains(q)))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredRecords;

    return Scaffold(
      drawer: const RoleBasedDrawer(),
      appBar: AppBar(
        title: Text(_title),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadRecords),
        ],
      ),
      floatingActionButton: _canMutate
          ? FloatingActionButton.extended(
              onPressed: () => _openRecordEditor(),
              icon: const Icon(Icons.add),
              label: const Text('Add'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search $_title...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: const OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          if (widget.module == 'audit_logs')
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 16,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Audit trail records are read-only and immutable.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _loadRecords,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadRecords,
                    child: items.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 120),
                              Center(child: Text('No $_title found.')),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final item = items[index];
                              final heading =
                                  (item['patientName'] ??
                                          item['cycleNumber'] ??
                                          item['action'] ??
                                          item['title'] ??
                                          item['id'] ??
                                          'Record')
                                      .toString();
                              final sub =
                                  (item['caseType'] ??
                                          item['operatorName'] ??
                                          item['actorName'] ??
                                          item['module'] ??
                                          '')
                                      .toString();
                              final notes =
                                  (item['notes'] ?? item['details'] ?? '')
                                      .toString();
                              final status =
                                  (item['status'] ?? item['createdAt'] ?? '')
                                      .toString();

                              return Card(
                                child: ListTile(
                                  title: Text(
                                    heading,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (sub.isNotEmpty) Text(sub),
                                      if (notes.isNotEmpty) Text(notes),
                                      if (status.isNotEmpty)
                                        Text(
                                          status,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                    ],
                                  ),
                                  trailing: _canMutate
                                      ? PopupMenuButton<String>(
                                          onSelected: (value) {
                                            if (value == 'edit') {
                                              _openRecordEditor(item);
                                            } else if (value == 'delete') {
                                              _deleteRecord(item);
                                            }
                                          },
                                          itemBuilder: (_) => const [
                                            PopupMenuItem(
                                              value: 'edit',
                                              child: Text('Edit'),
                                            ),
                                            PopupMenuItem(
                                              value: 'delete',
                                              child: Text('Delete'),
                                            ),
                                          ],
                                        )
                                      : null,
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
