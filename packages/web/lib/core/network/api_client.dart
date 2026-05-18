import 'package:dio/dio.dart' as dio;
import 'package:get/get.dart' hide Response;
import '../config/app_config.dart';
import '../services/secure_storage_service.dart';
import 'package:flutter/material.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();

  factory ApiClient() {
    return _instance;
  }

  late dio.Dio _dio;
  dio.Dio get dioClient => _dio;


  // ignore: unused_field
  final _storage = SecureStorageService();

  ApiClient._internal() {
    _dio = dio.Dio(
      dio.BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(milliseconds: AppConfig.requestTimeout),
        receiveTimeout: const Duration(milliseconds: AppConfig.requestTimeout),
      ),
    );

    _dio.interceptors.add(AuthInterceptor());
    _dio.interceptors.add(ErrorInterceptor());
  }

  Future<dio.Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool showError = true,
  }) async {
    return _dio.get(
      path,
      queryParameters: queryParameters,
      options: dio.Options(extra: {'showError': showError}),
    );
  }

  Future<dio.Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    bool showError = true,
  }) async {
    return _dio.post(
      path,
      data: data,
      queryParameters: queryParameters,
      options: dio.Options(extra: {'showError': showError}),
    );
  }

  Future<dio.Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    bool showError = true,
  }) async {
    return _dio.put(
      path,
      data: data,
      queryParameters: queryParameters,
      options: dio.Options(extra: {'showError': showError}),
    );
  }

  Future<dio.Response<T>> patch<T>(
    String path, {
    dynamic data,
    bool showError = true,
  }) async {
    return _dio.patch(
      path,
      data: data,
      options: dio.Options(extra: {'showError': showError}),
    );
  }

  Future<dio.Response<T>> delete<T>(String path, {bool showError = true}) async {
    return _dio.delete(
      path,
      options: dio.Options(extra: {'showError': showError}),
    );
  }

  void setAuthToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  void clearAuthToken() {
    _dio.options.headers.remove('Authorization');
  }
}

class AuthInterceptor extends dio.Interceptor {
  final _storage = SecureStorageService();

  @override
  Future<void> onRequest(
    dio.RequestOptions options,
    dio.RequestInterceptorHandler handler,
  ) async {
    final token = await _storage.read(StorageKeys.accessToken);
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    return handler.next(options);
  }

  @override
  Future<void> onError(
    dio.DioException err,
    dio.ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 401) {
      final refreshToken = await _storage.read(StorageKeys.refreshToken);
      if (refreshToken != null) {
        try {
          final response = await dio.Dio().post(
            '${AppConfig.apiBaseUrl}${ApiEndpoints.refresh}',
            data: {'refresh_token': refreshToken},
          );

          if (response.statusCode == 200) {
            final data = response.data['data'];
            await _storage.write(StorageKeys.accessToken, data['access_token']);
            await _storage.write(
              StorageKeys.refreshToken,
              data['refresh_token'],
            );

            final options = err.requestOptions;
            options.headers['Authorization'] = 'Bearer ${data['access_token']}';

            final retryClient = dio.Dio(
              dio.BaseOptions(baseUrl: AppConfig.apiBaseUrl),
            );
            final newResponse = await retryClient.request(
              options.path,
              options: dio.Options(
                method: options.method,
                headers: options.headers,
              ),
              data: options.data,
              queryParameters: options.queryParameters,
            );

            return handler.resolve(newResponse);
          }
        } catch (e) {
          await _storage.deleteAll();
          Get.offAllNamed('/login');
        }
      }
    }
    return handler.next(err);
  }
}

class ErrorInterceptor extends dio.Interceptor {
  @override
  Future<void> onError(
    dio.DioException err,
    dio.ErrorInterceptorHandler handler,
  ) async {
    final shouldShow = err.requestOptions.extra['showError'] != false;
    if (shouldShow && err.response?.statusCode != 401) {
      final errorMsg = _getErrorMessage(err);
      Get.snackbar(
        'Hata',
        errorMsg,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
    return handler.next(err);
  }

  String _getErrorMessage(dio.DioException error) {
    final response = error.response;
    final data = response?.data;

    if (error.type == dio.DioExceptionType.connectionError ||
        error.type == dio.DioExceptionType.connectionTimeout ||
        error.type == dio.DioExceptionType.receiveTimeout ||
        error.type == dio.DioExceptionType.sendTimeout) {
      return 'API sunucusuna ulaşılamıyor. Backend çalışıyor mu ve ${AppConfig.apiBaseUrl} adresi doğru mu kontrol edin.';
    }

    if (error.type == dio.DioExceptionType.unknown &&
        (error.message?.contains('XMLHttpRequest') ?? false)) {
      return 'Tarayıcı API isteğini engelledi. Backend/CORS ayarlarını ve ${AppConfig.apiBaseUrl} adresini kontrol edin.';
    }

    if (data is Map<String, dynamic>) {
      if (data['error'] is Map && data['error']['message'] is String) {
        return data['error']['message'] as String;
      }
      if (data['message'] is String) {
        return data['message'] as String;
      }
      if (data['detail'] is String) {
        return data['detail'] as String;
      }
      if (data['detail'] is List) {
        return (data['detail'] as List)
            .map((item) => item.toString())
            .join('\n');
      }
      if (data['detail'] is Map && data['detail']['message'] is String) {
        return data['detail']['message'] as String;
      }
      return 'Sunucudan beklenmeyen bir yanıt alındı.';
    }

    if (data is String && data.isNotEmpty) {
      return data;
    }

    if (response?.statusMessage != null &&
        response?.statusMessage!.isNotEmpty == true) {
      return response!.statusMessage!;
    }

    return error.message ?? 'Bağlantı hatası';
  }
}
