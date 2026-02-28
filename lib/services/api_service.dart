import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

class ApiService {
  static final Dio _dio = Dio();
  static const String baseUrl =
      'https://your-api-domain.com/api'; // Replace with your actual API URL

  static String? _authToken;

  // Initialize the API service
  static void initialize({String? authToken}) {
    _authToken = authToken;
    _setupInterceptors();
  }

  static void _setupInterceptors() {
    _dio.interceptors.clear();

    // Request interceptor
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // Add authorization header if token exists
          if (_authToken != null) {
            options.headers['Authorization'] = 'Bearer $_authToken';
          }

          // Add default headers
          options.headers['Content-Type'] = 'application/json';
          options.headers['Accept'] = 'application/json';

          debugPrint('REQUEST: ${options.method} ${options.uri}');
          handler.next(options);
        },
        onResponse: (response, handler) {
          debugPrint(
              'RESPONSE: ${response.statusCode} ${response.requestOptions.uri}');
          handler.next(response);
        },
        onError: (error, handler) {
          debugPrint('ERROR: ${error.message}');
          handler.next(error);
        },
      ),
    );
  }

  // Set authentication token
  static void setAuthToken(String token) {
    _authToken = token;
    _setupInterceptors();
  }

  // Clear authentication token
  static void clearAuthToken() {
    _authToken = null;
    _setupInterceptors();
  }

  // Generic GET request
  static Future<ApiResponse<T>> get<T>(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get(
        '$baseUrl$endpoint',
        queryParameters: queryParameters,
      );

      return ApiResponse<T>.success(response.data);
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return ApiResponse<T>.error('Unexpected error: ${e.toString()}');
    }
  }

  // Generic POST request
  static Future<ApiResponse<T>> post<T>(
    String endpoint, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.post(
        '$baseUrl$endpoint',
        data: data,
        queryParameters: queryParameters,
      );

      return ApiResponse<T>.success(response.data);
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return ApiResponse<T>.error('Unexpected error: ${e.toString()}');
    }
  }

  // Generic PUT request
  static Future<ApiResponse<T>> put<T>(
    String endpoint, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.put(
        '$baseUrl$endpoint',
        data: data,
        queryParameters: queryParameters,
      );

      return ApiResponse<T>.success(response.data);
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return ApiResponse<T>.error('Unexpected error: ${e.toString()}');
    }
  }

  // Generic DELETE request
  static Future<ApiResponse<T>> delete<T>(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.delete(
        '$baseUrl$endpoint',
        queryParameters: queryParameters,
      );

      return ApiResponse<T>.success(response.data);
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return ApiResponse<T>.error('Unexpected error: ${e.toString()}');
    }
  }

  // Upload file with progress
  static Future<ApiResponse<T>> uploadFile<T>(
    String endpoint, {
    required String filePath,
    required String fieldName,
    Map<String, dynamic>? additionalData,
    Function(int, int)? onProgress,
  }) async {
    try {
      final formData = FormData.fromMap({
        fieldName: await MultipartFile.fromFile(filePath),
        ...?additionalData,
      });

      final response = await _dio.post(
        '$baseUrl$endpoint',
        data: formData,
        onSendProgress: onProgress,
      );

      return ApiResponse<T>.success(response.data);
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return ApiResponse<T>.error('Unexpected error: ${e.toString()}');
    }
  }

  // Handle Dio errors
  static ApiResponse<T> _handleDioError<T>(DioException e) {
    String errorMessage;

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
        errorMessage =
            'Connection timeout. Please check your internet connection.';
        break;
      case DioExceptionType.sendTimeout:
        errorMessage = 'Send timeout. Please try again.';
        break;
      case DioExceptionType.receiveTimeout:
        errorMessage = 'Receive timeout. Please try again.';
        break;
      case DioExceptionType.badResponse:
        if (e.response?.statusCode == 401) {
          errorMessage = 'Authentication failed. Please login again.';
        } else if (e.response?.statusCode == 403) {
          errorMessage =
              'Access denied. You don\'t have permission for this action.';
        } else if (e.response?.statusCode == 404) {
          errorMessage = 'Resource not found.';
        } else if (e.response?.statusCode == 500) {
          errorMessage = 'Server error. Please try again later.';
        } else {
          errorMessage = e.response?.data['message'] ??
              'Server error (${e.response?.statusCode})';
        }
        break;
      case DioExceptionType.cancel:
        errorMessage = 'Request was cancelled.';
        break;
      case DioExceptionType.connectionError:
        errorMessage =
            'Network connection error. Please check your internet connection.';
        break;
      default:
        errorMessage = 'Something went wrong. Please try again.';
    }

    return ApiResponse<T>.error(
      errorMessage,
      statusCode: e.response?.statusCode,
    );
  }

  // Specific API endpoints for the safety management app

  // User authentication
  static Future<ApiResponse<Map<String, dynamic>>> login({
    required String email,
    required String password,
  }) async {
    return await post('/auth/login', data: {
      'email': email,
      'password': password,
    });
  }

  static Future<ApiResponse<Map<String, dynamic>>> register({
    required String email,
    required String password,
    required String name,
    String? companyId,
  }) async {
    return await post('/auth/register', data: {
      'email': email,
      'password': password,
      'name': name,
      if (companyId != null) 'company_id': companyId,
    });
  }

  // Safety reports
  static Future<ApiResponse<Map<String, dynamic>>> createSafetyReport({
    required Map<String, dynamic> reportData,
  }) async {
    return await post('/safety-reports', data: reportData);
  }

  static Future<ApiResponse<List<dynamic>>> getSafetyReports({
    int? page,
    int? limit,
  }) async {
    return await get('/safety-reports', queryParameters: {
      if (page != null) 'page': page,
      if (limit != null) 'limit': limit,
    });
  }

  // Image upload
  static Future<ApiResponse<Map<String, dynamic>>> uploadSafetyImage({
    required String imagePath,
    String? reportId,
    String? description,
    Function(int, int)? onProgress,
  }) async {
    return await uploadFile(
      '/safety-images/upload',
      filePath: imagePath,
      fieldName: 'image',
      additionalData: {
        if (reportId != null) 'report_id': reportId,
        if (description != null) 'description': description,
      },
      onProgress: onProgress,
    );
  }

  // Emergency contacts
  static Future<ApiResponse<Map<String, dynamic>>> addEmergencyContact({
    required String name,
    required String phone,
    String? email,
    String? relationship,
  }) async {
    return await post('/emergency-contacts', data: {
      'name': name,
      'phone': phone,
      if (email != null) 'email': email,
      if (relationship != null) 'relationship': relationship,
    });
  }

  static Future<ApiResponse<List<dynamic>>> getEmergencyContacts() async {
    return await get('/emergency-contacts');
  }

  // Notifications
  static Future<ApiResponse<Map<String, dynamic>>> sendEmergencyAlert({
    required String message,
    List<String>? recipientIds,
  }) async {
    return await post('/notifications/emergency-alert', data: {
      'message': message,
      if (recipientIds != null) 'recipient_ids': recipientIds,
    });
  }

  // Company/Team management
  static Future<ApiResponse<List<dynamic>>> getTeamMembers() async {
    return await get('/team-members');
  }

  static Future<ApiResponse<Map<String, dynamic>>> inviteTeamMember({
    required String email,
    required String role,
  }) async {
    return await post('/team-members/invite', data: {
      'email': email,
      'role': role,
    });
  }

  // Safety protocols
  static Future<ApiResponse<List<dynamic>>> getSafetyProtocols() async {
    return await get('/safety-protocols');
  }

  static Future<ApiResponse<Map<String, dynamic>>> markProtocolComplete({
    required String protocolId,
    Map<String, dynamic>? completionData,
  }) async {
    return await post('/safety-protocols/$protocolId/complete',
        data: completionData);
  }
}

// API Response wrapper class
class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? error;
  final int? statusCode;

  ApiResponse._({
    required this.success,
    this.data,
    this.error,
    this.statusCode,
  });

  factory ApiResponse.success(T data) {
    return ApiResponse._(
      success: true,
      data: data,
    );
  }

  factory ApiResponse.error(String error, {int? statusCode}) {
    return ApiResponse._(
      success: false,
      error: error,
      statusCode: statusCode,
    );
  }

  bool get isSuccess => success;
  bool get isError => !success;
}
