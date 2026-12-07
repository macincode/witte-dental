import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' hide FormData, Response;
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/handlers/error_handler.dart';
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
          return handler.next(options);
        },
        onResponse: (response, handler) {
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
      ),
    );
  }

  final Dio _dio;

  Future<void> _handleDeactivatedSession(String? message) async {
    await HiveService.clearAllData();
    if (Get.currentRoute != AppConstants.loginRoute) {
      Get.offAllNamed(AppConstants.loginRoute);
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
      return await _dio.get(
        path,
        queryParameters: queryParameters,
        options:
            options ??
            Options(
              validateStatus: (status) => status != null && status <= 422,
              sendTimeout: const Duration(seconds: 60),
              receiveTimeout: const Duration(seconds: 60),
              headers: headers,
            ),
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
    try {
      return await _dio.post(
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
      );
    } on DioException catch (e) {
      unawaited(_handleDioError(e));
      rethrow;
    } catch (e) {
      throw Exception('Failed to post data: $e');
    }
  }

  Future<Response> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.put(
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
      );
    } on DioException catch (e) {
      unawaited(_handleDioError(e));
      rethrow;
    } catch (e) {
      throw Exception('Failed to update data: $e');
    }
  }

  Future<Response> patch(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.patch(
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
      );
    } on DioException catch (e) {
      unawaited(_handleDioError(e));
      rethrow;
    } catch (e) {
      throw Exception('Failed to patch data: $e');
    }
  }

  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.delete(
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
      );
    } on DioException catch (e) {
      unawaited(_handleDioError(e));
      rethrow;
    } catch (e) {
      throw Exception('Failed to delete data: $e');
    }
  }

  Future<void> _handleDioError(DioException e) async {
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
