import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:dio/dio.dart' show DioException, Options;
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:witte_dental_pms/core/controllers/network_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';

class OfflineSyncService extends GetxController {
  static const String queueBoxName = 'offline_sync_queue_box';
  static const int _maxRetryCount = 8;

  final RxInt pendingCount = 0.obs;
  final RxBool isSyncing = false.obs;
  final RxnString lastSyncError = RxnString();
  final Rxn<DateTime> lastSyncedAt = Rxn<DateTime>();

  Box<String>? _box;
  Timer? _backoffTimer;
  Worker? _connectivityWorker;
  bool _syncLock = false;

  Future<void> init() async {
    if (!Hive.isBoxOpen(queueBoxName)) {
      try {
        _box = await Hive.openBox<String>(queueBoxName);
      } catch (_) {
        await Hive.deleteBoxFromDisk(queueBoxName);
        _box = await Hive.openBox<String>(queueBoxName);
      }
    } else {
      _box = Hive.box<String>(queueBoxName);
    }

    _refreshPendingCount();

    if (Get.isRegistered<NetworkController>()) {
      final network = Get.find<NetworkController>();
      _connectivityWorker?.dispose();
      _connectivityWorker = ever<bool>(network.connectedRx, (connected) {
        if (connected && pendingCount.value > 0) {
          unawaited(syncPendingMutations(force: true));
        }
      });

      if (network.isConnected && pendingCount.value > 0) {
        unawaited(syncPendingMutations(force: true));
      }
    }
  }

  @override
  void onClose() {
    _backoffTimer?.cancel();
    _connectivityWorker?.dispose();
    super.onClose();
  }

  bool canQueueRequest({
    required String method,
    required String path,
    dynamic data,
    Options? options,
  }) {
    if (options?.extra?['skipOfflineQueue'] == true) return false;
    final upper = method.toUpperCase();
    if (upper != 'POST' &&
        upper != 'PUT' &&
        upper != 'PATCH' &&
        upper != 'DELETE') {
      return false;
    }

    // Only queue JSON-serializable payloads (skip multipart uploads).
    if (data != null && data is! Map && data is! List && data is! String) {
      return false;
    }

    // Never offline-queue auth, session switch, payment order/verify, or version checks.
    final p = path.toLowerCase();
    const excludedFragments = [
      '/login',
      '/check_patient_mobile',
      '/logout',
      '/patient-payments/',
      '/switch',
      '/app-version',
      '/device-tokens',
      '/generate_ai_summary',
      '/list_salaries',
      '/accountslist',
      '/payment_list',
    ];
    for (final frag in excludedFragments) {
      if (p.contains(frag)) return false;
    }

    // Queue write operations on known resource endpoints (store/update/delete/clinical-ops).
    if (upper == 'GET') return false;
    return true;
  }

  Future<void> enqueue({
    required String method,
    required String path,
    dynamic data,
    Map<String, dynamic>? queryParameters,
    String? label,
  }) async {
    final box = _box;
    if (box == null) return;

    final now = DateTime.now();
    final id = '${now.microsecondsSinceEpoch}_${box.length}';
    final entry = <String, dynamic>{
      'id': id,
      'method': method.toUpperCase(),
      'path': path,
      if (data != null) 'data': data,
      if (queryParameters != null) 'queryParameters': queryParameters,
      if (label != null && label.isNotEmpty) 'label': label,
      'retryCount': 0,
      'createdAt': now.toIso8601String(),
      'nextRetryAt': now.add(const Duration(seconds: 2)).toIso8601String(),
    };

    await box.put(id, jsonEncode(entry));
    _refreshPendingCount();
    _scheduleNextAttempt();
    dPrint(
      'Queued offline ${method.toUpperCase()} $path (pending: ${pendingCount.value})',
    );
  }

  Duration _backoffForRetry(int retryCount) {
    final exponent = retryCount.clamp(0, 7);
    final seconds = math.min(300, math.pow(2, exponent).toInt() * 2);
    return Duration(seconds: seconds);
  }

  Future<void> syncPendingMutations({bool force = false}) async {
    final box = _box;
    if (box == null || box.isEmpty || _syncLock) return;
    if (Get.isRegistered<NetworkController>() &&
        !Get.find<NetworkController>().isConnected) {
      return;
    }
    if (!Get.isRegistered<ApiServices>()) return;

    _syncLock = true;
    isSyncing.value = true;
    lastSyncError.value = null;

    final api = Get.find<ApiServices>();
    var syncedAny = false;

    try {
      final keys = box.keys.toList();
      final now = DateTime.now();

      for (final key in keys) {
        final raw = box.get(key);
        if (raw == null) continue;

        Map<String, dynamic> item;
        try {
          item = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        } catch (_) {
          await box.delete(key);
          continue;
        }

        final retryCount = (item['retryCount'] as num?)?.toInt() ?? 0;
        if (!force && retryCount >= _maxRetryCount) {
          continue;
        }

        final nextRetryAt = DateTime.tryParse(
          (item['nextRetryAt'] ?? '').toString(),
        );
        if (!force && nextRetryAt != null && now.isBefore(nextRetryAt)) {
          continue;
        }

        final method = (item['method'] ?? 'POST').toString();
        final path = (item['path'] ?? '').toString();
        final data = item['data'];
        final qpRaw = item['queryParameters'];
        final qp = qpRaw is Map ? Map<String, dynamic>.from(qpRaw) : null;

        try {
          final res = await api.replayQueuedRequest(
            method,
            path,
            data: data,
            queryParameters: qp,
          );
          final status = res.statusCode ?? 500;
          if (status >= 200 && status < 300) {
            await box.delete(key);
            syncedAny = true;
            dPrint('Synced offline $method $path');
          } else if (status >= 400 &&
              status < 500 &&
              status != 408 &&
              status != 429) {
            // Permanent client validation failure — drop from infinite retry queue and expose reason.
            lastSyncError.value = ApiServices.extractErrorMessage(
              res.data,
              fallback: 'Offline change rejected ($status) for $path',
            );
            await box.delete(key);
          } else {
            await _rescheduleWithBackoff(box, key, item, retryCount);
            break;
          }
        } on DioException catch (e) {
          final status = e.response?.statusCode;
          if (status != null &&
              status >= 400 &&
              status < 500 &&
              status != 408 &&
              status != 429) {
            lastSyncError.value = ApiServices.extractErrorMessage(
              e.response?.data,
              fallback: 'Offline change rejected ($status)',
            );
            await box.delete(key);
          } else {
            await _rescheduleWithBackoff(box, key, item, retryCount);
            break;
          }
        } catch (_) {
          await _rescheduleWithBackoff(box, key, item, retryCount);
          break;
        }
      }

      if (syncedAny) {
        lastSyncedAt.value = DateTime.now();
        if (Get.isRegistered<NetworkController>()) {
          Get.find<NetworkController>().recordConnectivityRestored();
        }
      }
    } finally {
      _refreshPendingCount();
      _scheduleNextAttempt();
      isSyncing.value = false;
      _syncLock = false;
    }
  }

  Future<void> _rescheduleWithBackoff(
    Box<String> box,
    dynamic key,
    Map<String, dynamic> item,
    int retryCount,
  ) async {
    final nextRetry = retryCount + 1;
    final delay = _backoffForRetry(nextRetry);
    item['retryCount'] = nextRetry;
    item['nextRetryAt'] = DateTime.now().add(delay).toIso8601String();
    await box.put(key, jsonEncode(item));
  }

  void _refreshPendingCount() {
    pendingCount.value = _box?.length ?? 0;
  }

  void _scheduleNextAttempt() {
    _backoffTimer?.cancel();
    final box = _box;
    if (box == null || box.isEmpty) return;

    DateTime? earliest;
    for (final raw in box.values) {
      try {
        final item = jsonDecode(raw) as Map<String, dynamic>;
        final retryCount = (item['retryCount'] as num?)?.toInt() ?? 0;
        if (retryCount >= _maxRetryCount) continue;
        final at = DateTime.tryParse((item['nextRetryAt'] ?? '').toString());
        if (at != null && (earliest == null || at.isBefore(earliest))) {
          earliest = at;
        }
      } catch (_) {}
    }

    if (earliest == null) return;
    final delay = earliest.difference(DateTime.now());
    _backoffTimer = Timer(
      delay.isNegative ? const Duration(seconds: 1) : delay,
      () => unawaited(syncPendingMutations()),
    );
  }

  Future<void> clearQueue() async {
    _backoffTimer?.cancel();
    await _box?.clear();
    lastSyncError.value = null;
    _refreshPendingCount();
  }
}
