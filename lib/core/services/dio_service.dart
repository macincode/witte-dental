import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' hide FormData, Response;
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/network_controller.dart';
import 'package:witte_dental_pms/core/handlers/error_handler.dart';
import 'package:witte_dental_pms/core/services/offline_sync_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';

class ApiServices {
  ApiServices()
    : _dio = Dio(
        BaseOptions(
          baseUrl: ApiEndpoints.baseUrl,
          connectTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      ) {
    (_dio.httpClientAdapter as IOHttpClientAdapter).createHttpClient = () {
      return HttpClient()
        ..idleTimeout = const Duration(seconds: 3)
        ..connectionTimeout = const Duration(seconds: 15)
        ..maxConnectionsPerHost = 6
        ..badCertificateCallback = ((cert, host, port) {
          if (!kDebugMode) return false;
          return host == 'localhost' ||
              host == '127.0.0.1' ||
              host == '10.0.2.2';
        })
        ..findProxy = ((uri) => 'DIRECT');
    };

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final hiveService = Get.find<HiveService>();
          final authResponse = hiveService.getAuthResponse();
          if (options.path.startsWith('http://localhost') ||
              options.path.startsWith('http://127.0.0.1')) {
            options.baseUrl = '';
          }

          final isAuthEntryRoute =
              options.path.contains('/enhanced/login') ||
              options.path.contains('/check_patient_mobile') ||
              options.path.contains('/superadmin/login') ||
              options.path.contains('/admin/login') ||
              options.path.contains('/saas/login') ||
              options.path.endsWith('/login');

          if (!isAuthEntryRoute && authResponse?.token != null) {
            options.headers['Authorization'] = 'Bearer ${authResponse!.token}';

            final businessId = hiveService.getActiveBusinessId();
            if (businessId != null &&
                !options.headers.containsKey('X-Business-ID')) {
              options.headers['X-Business-ID'] = businessId.toString();
            }

            final hospitalId = hiveService.getActiveHospitalId();
            if (hospitalId != null &&
                !options.headers.containsKey('X-Hospital-ID')) {
              options.headers['X-Hospital-ID'] = hospitalId.toString();
            }

            dPrint(
              'Request: ${options.method} ${options.path} '
              '[Biz:${options.headers['X-Business-ID']}, Hosp:${options.headers['X-Hospital-ID']}]',
            );
          } else {
            dPrint('Request: ${options.method} ${options.path}');
          }
          options.extra['_startedAtMs'] = DateTime.now().millisecondsSinceEpoch;
          return handler.next(options);
        },
        onResponse: (response, handler) {
          final startedAt = response.requestOptions.extra['_startedAtMs'];
          if (startedAt is int && Get.isRegistered<NetworkController>()) {
            final elapsed = DateTime.now().millisecondsSinceEpoch - startedAt;
            Get.find<NetworkController>().recordRequestLatency(elapsed);
          }
          dPrint(
            'Response: ${response.statusCode} ${response.requestOptions.path}',
          );
          final data = response.data;
          if (response.statusCode == 401 &&
              data is Map &&
              data['account_deactivated'] == true) {
            unawaited(_handleDeactivatedSession(data['error']?.toString()));
          }
          return handler.next(response);
        },
        onError: (error, handler) async {
          if (Get.isRegistered<NetworkController>()) {
            final isConnDrop =
                error.type == DioExceptionType.connectionError ||
                error.type == DioExceptionType.connectionTimeout ||
                error.error is SocketException;
            if (isConnDrop) {
              unawaited(
                Get.find<NetworkController>().recordConnectivityError(
                  offlineHint: true,
                ),
              );
            }
          }
          if (_shouldRetryTransientConnectionError(error)) {
            final opts = error.requestOptions;
            final retryCount = (opts.extra['retryCount'] as int?) ?? 0;
            if (retryCount < 2) {
              opts.extra['retryCount'] = retryCount + 1;
              opts.headers['Connection'] = 'close';
              dPrint(
                'Retrying ${opts.method} ${opts.path} (${retryCount + 1}/2) after transient connection drop',
              );
              await Future<void>.delayed(
                Duration(milliseconds: 150 * (retryCount + 1)),
              );
              try {
                final response = await _dio.fetch(opts);
                return handler.resolve(response);
              } on DioException catch (retryError) {
                return handler.next(retryError);
              } catch (_) {
                return handler.next(error);
              }
            }
          }
          return handler.next(error);
        },
      ),
    );
  }

  static bool _shouldRetryTransientConnectionError(DioException error) {
    final method = error.requestOptions.method.toUpperCase();
    final isIdempotent =
        method == 'GET' ||
        error.requestOptions.extra['retryOnConnectionReset'] == true;
    if (!isIdempotent) return false;

    if (error.error is HttpException || error.error is SocketException) {
      return true;
    }

    final text = '${error.message ?? ''} ${error.error ?? ''}'.toLowerCase();
    return text.contains('connection closed before full header was received') ||
        text.contains('connection closed while receiving data') ||
        text.contains('connection reset by peer') ||
        text.contains('broken pipe');
  }

  final Dio _dio;

  Future<void> _handleDeactivatedSession(String? message) async {
    await HiveService.clearAllData();
    if (Get.currentRoute != AppConstants.loginRoute) {
      unawaited(Get.offAllNamed(AppConstants.loginRoute));
      Get.snackbar(
        'Session Ended',
        message ?? 'Your account has been deactivated.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  static String extractErrorMessage(
    dynamic data, {
    String fallback = 'Request failed. Please try again.',
  }) {
    if (data is Map) {
      if (data['errors'] is Map) {
        final errors = data['errors'] as Map;
        for (final value in errors.values) {
          if (value is List && value.isNotEmpty) {
            return value.first.toString();
          }
          if (value != null) {
            return value.toString();
          }
        }
      } else if (data['errors'] is List &&
          (data['errors'] as List).isNotEmpty) {
        return (data['errors'] as List).first.toString();
      }
      final msg = data['message'] ?? data['error'];
      if (msg != null && msg.toString().trim().isNotEmpty) {
        return msg.toString();
      }
      // Handle bare Laravel validator JSON maps, e.g. {"field": ["Error text"]}.
      for (final entry in data.entries) {
        final v = entry.value;
        if (v is List && v.isNotEmpty) {
          return v.first.toString();
        }
        if (v is String && v.trim().isNotEmpty && entry.key != 'status') {
          return v.trim();
        }
      }
    }
    return fallback;
  }

  /// Converts a caught exception (typically [DioException]) into a concise,
  /// user-safe message without exposing raw URLs or stack details.
  static String friendlyError(
    Object error, {
    String fallback = 'Request failed. Please try again.',
  }) {
    if (error is DioException) {
      final responseData = error.response?.data;
      final extracted = extractErrorMessage(responseData, fallback: '');
      if (extracted.isNotEmpty) return extracted;
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.error is SocketException) {
        return 'Connection unavailable. Please check your network and retry.';
      }
      if (error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return 'The server took too long to respond. Please try again.';
      }
      return fallback;
    }
    if (error is SocketException) {
      return 'Connection unavailable. Please check your network and retry.';
    }
    return fallback;
  }

  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, String>? headers,
  }) async {
    try {
      final resolvedOptions = options != null
          ? options.copyWith(
              validateStatus:
                  options.validateStatus ??
                  (status) => status != null && status <= 422,
              sendTimeout: options.sendTimeout ?? const Duration(seconds: 60),
              receiveTimeout:
                  options.receiveTimeout ?? const Duration(seconds: 60),
              headers: headers != null
                  ? {...?options.headers, ...headers}
                  : options.headers,
            )
          : Options(
              validateStatus: (status) => status != null && status <= 422,
              sendTimeout: const Duration(seconds: 60),
              receiveTimeout: const Duration(seconds: 60),
              headers: headers,
            );
      return await _dio.get(
        path,
        queryParameters: queryParameters,
        options: resolvedOptions,
      );
    } on DioException catch (e) {
      unawaited(_handleDioError(e));
      rethrow;
    } catch (e) {
      throw Exception('Failed to load data: $e');
    }
  }

  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _executeMutation(
      method: 'POST',
      path: path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      failurePrefix: 'Failed to post data',
      execute: () => _dio.post(
        path,
        data: data,
        queryParameters: queryParameters,
        options:
            options ??
            Options(
              validateStatus: (status) => status != null && status <= 422,
              sendTimeout: const Duration(seconds: 60),
              receiveTimeout: const Duration(seconds: 60),
            ),
      ),
    );
  }

  Future<Response> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _executeMutation(
      method: 'PUT',
      path: path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      failurePrefix: 'Failed to update data',
      execute: () => _dio.put(
        path,
        data: data,
        queryParameters: queryParameters,
        options:
            options ??
            Options(
              validateStatus: (status) => status != null && status <= 422,
              sendTimeout: const Duration(seconds: 60),
              receiveTimeout: const Duration(seconds: 60),
            ),
      ),
    );
  }

  Future<Response> patch(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _executeMutation(
      method: 'PATCH',
      path: path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      failurePrefix: 'Failed to patch data',
      execute: () => _dio.patch(
        path,
        data: data,
        queryParameters: queryParameters,
        options:
            options ??
            Options(
              validateStatus: (status) => status != null && status <= 422,
              sendTimeout: const Duration(seconds: 60),
              receiveTimeout: const Duration(seconds: 60),
            ),
      ),
    );
  }

  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _executeMutation(
      method: 'DELETE',
      path: path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      failurePrefix: 'Failed to delete data',
      execute: () => _dio.delete(
        path,
        data: data,
        queryParameters: queryParameters,
        options:
            options ??
            Options(
              validateStatus: (status) => status != null && status <= 422,
              sendTimeout: const Duration(seconds: 60),
              receiveTimeout: const Duration(seconds: 60),
            ),
      ),
    );
  }

  Future<Response> replayQueuedRequest(
    String method,
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
  }) {
    final opts = Options(
      method: method.toUpperCase(),
      validateStatus: (status) => status != null && status <= 499,
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      extra: const {'skipOfflineQueue': true, 'suppressErrorPage': true},
    );
    return _dio.request(
      path,
      data: data,
      queryParameters: queryParameters,
      options: opts,
    );
  }

  bool _isConnectivityFailure(DioException e) {
    return e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.error is SocketException;
  }

  Future<Response> _executeMutation({
    required String method,
    required String path,
    required dynamic data,
    required Map<String, dynamic>? queryParameters,
    required Options? options,
    required String failurePrefix,
    required Future<Response> Function() execute,
  }) async {
    final syncService = Get.isRegistered<OfflineSyncService>()
        ? Get.find<OfflineSyncService>()
        : null;
    final network = Get.isRegistered<NetworkController>()
        ? Get.find<NetworkController>()
        : null;
    final canQueue =
        syncService != null &&
        syncService.canQueueRequest(
          method: method,
          path: path,
          data: data,
          options: options,
        );

    if (canQueue && network != null && !network.isConnected) {
      await syncService.enqueue(
        method: method,
        path: path,
        data: data,
        queryParameters: queryParameters,
      );
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 202,
        statusMessage: 'Queued Offline',
        data: {
          'status': true,
          'offline_queued': true,
          'queued': true,
          'message': 'Saved offline. Will sync automatically when reconnected.',
        },
      );
    }

    try {
      return await execute();
    } on DioException catch (e) {
      if (canQueue && _isConnectivityFailure(e)) {
        await syncService.enqueue(
          method: method,
          path: path,
          data: data,
          queryParameters: queryParameters,
        );
        return Response(
          requestOptions: e.requestOptions,
          statusCode: 202,
          statusMessage: 'Queued Offline',
          data: {
            'status': true,
            'offline_queued': true,
            'queued': true,
            'message': 'Connection dropped. Saved offline and will auto-sync.',
          },
        );
      }
      unawaited(_handleDioError(e));
      rethrow;
    } catch (e) {
      throw Exception('$failurePrefix: $e');
    }
  }

  Future<void> _handleDioError(DioException e) async {
    if (e.requestOptions.extra['suppressErrorPage'] == true) {
      return;
    }

    String errorMessage;

    if (e.type == DioExceptionType.connectionTimeout) {
      errorMessage = 'Connection timed out. Please check your internet.';
    } else if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.unknown) {
      if (e.error is SocketException) {
        final connectivity = await Connectivity().checkConnectivity();
        if (connectivity.isEmpty ||
            connectivity.every((result) => result == ConnectivityResult.none)) {
          errorMessage = 'No Internet Connection. Please check your network.';
        } else {
          final online = await hasInternet();
          errorMessage = online
              ? 'Server unreachable. Please try again later.'
              : 'No Internet Access. Please check your connection.';
        }
      } else if (e.error is HttpException ||
          '${e.message ?? ''} ${e.error ?? ''}'.toLowerCase().contains(
            'connection closed before full header was received',
          )) {
        errorMessage =
            'The server closed the connection unexpectedly. Please try again.';
      } else {
        errorMessage = 'Network error occurred';
      }
    } else if (e.type == DioExceptionType.badResponse) {
      errorMessage =
          'Server returned error ${e.response?.statusCode ?? "Unknown"}: ${e.response?.statusMessage ?? "No message"}';
    } else {
      errorMessage = 'Unknown network error: ${e.message}';
    }

    if (Get.currentRoute != '/error') {
      dPrint(errorMessage);
      unawaited(Get.to(() => ErrorPage(message: errorMessage)));
    }
  }

  Future<bool> hasInternet() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } on SocketException catch (_) {
      return false;
    }
  }
}
