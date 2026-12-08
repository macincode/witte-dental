import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

enum NetworkQuality { online, degraded, offline }

class NetworkController extends GetxController {
  final RxBool _isConnected = true.obs;
  final Rx<NetworkQuality> _quality = NetworkQuality.online.obs;
  final RxInt _lastLatencyMs = 0.obs;
  int _consecutiveFailures = 0;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  bool get isConnected => _isConnected.value;
  NetworkQuality get quality => _quality.value;
  bool get isDegraded => _quality.value == NetworkQuality.degraded;
  int get lastLatencyMs => _lastLatencyMs.value;
  RxBool get connectedRx => _isConnected;

  @override
  void onInit() {
    super.onInit();
    _checkInitialConnection();
    _listenToConnectivityChanges();
  }

  Future<void> _checkInitialConnection() async {
    try {
      final result = await Connectivity().checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (_) {}
  }

  void _listenToConnectivityChanges() {
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
      _updateConnectionStatus,
    );
  }

  Future<void> _updateConnectionStatus(List<ConnectivityResult> results) async {
    final hasInterface =
        results.isNotEmpty && !results.contains(ConnectivityResult.none);
    if (!hasInterface) {
      _isConnected.value = false;
      _quality.value = NetworkQuality.offline;
      return;
    }

    _isConnected.value = true;
    if (_consecutiveFailures >= 2 || _lastLatencyMs.value > 3500) {
      _quality.value = NetworkQuality.degraded;
    } else {
      _quality.value = NetworkQuality.online;
    }
  }

  void recordRequestLatency(int milliseconds) {
    _lastLatencyMs.value = milliseconds;
    _consecutiveFailures = 0;
    if (!_isConnected.value) {
      _isConnected.value = true;
    }
    _quality.value = milliseconds > 3500
        ? NetworkQuality.degraded
        : NetworkQuality.online;
  }

  Future<void> recordConnectivityError({bool offlineHint = false}) async {
    _consecutiveFailures++;
    if (offlineHint) {
      await checkConnection();
      return;
    }
    if (_isConnected.value) {
      _quality.value = NetworkQuality.degraded;
    }
  }

  void recordConnectivityRestored() {
    _consecutiveFailures = 0;
    _isConnected.value = true;
    _quality.value = NetworkQuality.online;
  }

  Future<bool> checkConnection() async {
    try {
      final result = await Connectivity().checkConnectivity();
      final hasInterface =
          result.isNotEmpty && !result.contains(ConnectivityResult.none);
      if (!hasInterface) {
        _isConnected.value = false;
        _quality.value = NetworkQuality.offline;
        return false;
      }

      if (!kIsWeb) {
        try {
          final stopwatch = Stopwatch()..start();
          final lookup = await InternetAddress.lookup('witteapp.macincode.com')
              .timeout(const Duration(seconds: 4));
          stopwatch.stop();
          if (lookup.isNotEmpty && lookup.first.rawAddress.isNotEmpty) {
            recordRequestLatency(stopwatch.elapsedMilliseconds);
            return true;
          }
        } catch (_) {
          // Fallback: keep interface state as degraded if DNS probe fails
          _isConnected.value = true;
          _quality.value = NetworkQuality.degraded;
          return true;
        }
      }

      await _updateConnectionStatus(result);
      return _isConnected.value;
    } catch (_) {
      return _isConnected.value;
    }
  }

  @override
  void onClose() {
    _connectivitySubscription?.cancel();
    super.onClose();
  }
}
