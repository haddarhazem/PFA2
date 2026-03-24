import 'package:dio/dio.dart';
import 'package:invoice_scanner/core/network/auth_interceptor.dart';
import 'package:invoice_scanner/core/network/token_refresh_interceptor.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';

/// Central HTTP client for all API requests in the app
///
/// This class acts as a singleton - only ONE instance exists throughout the app lifetime.
/// All requests (login, register, upload, list, delete) go through this client.
///
/// Why a singleton?
/// - Centralized token management (interceptors add Authorization header once)
/// - Centralized error handling
/// - Centralized configuration (base URL, timeouts)
/// - Consistent behavior across all API calls
///
/// Usage:
/// ```dart
/// var client = ApiClient();
/// var response = await client.get('/auth/profile');
/// var loginResponse = await client.post('/auth/login', data: {'email': '...', 'password': '...'});
/// ```
class ApiClient {
  // Static instance - holds the one and only ApiClient object
  static final ApiClient _instance = ApiClient._internal();

  // The actual Dio instance that makes HTTP requests
  late Dio dio;

  // Private constructor - prevents anyone from doing 'new ApiClient()'
  // Only _internal() can create instances
  ApiClient._internal() {
    _initializeDio();
  }

  // Factory constructor - returns the singleton instance
  // Every time you call ApiClient(), this returns the SAME object
  factory ApiClient() {
    return _instance;
  }

  /// Initialize Dio with configuration
  /// This runs once when the app starts
  void _initializeDio() {
    // Create Dio instance with base options
    dio = Dio(
      BaseOptions(
        // ── BASE URL CONFIGURATION ──
        // For development: use localhost:8000
        // For production: use your backend domain
        baseUrl: _getBaseUrl(),

        // ── TIMEOUT CONFIGURATION ──
        // If server doesn't respond in 30 seconds, fail the request
        // Prevents app from hanging forever waiting for a slow server
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),

        // ── RESPONSE FORMAT ──
        // Expect JSON responses from the backend
        contentType: 'application/json',
        responseType: ResponseType.json,

        // ── VALIDATION ──
        // Accept any status code (we'll handle errors manually in interceptors)
        // This allows us to catch 401, 409, 500, etc. without throwing immediately
        validateStatus: (status) => true,
      ),
    );

    // Add Authentication Interceptor (Injects Bearer token into requests)
    dio.interceptors.add(AuthInterceptor(TokenStorageService()));

    // Add Token Refresh Interceptor (Handles 401 errors and refreshes tokens)
    dio.interceptors.add(TokenRefreshInterceptor(dio, TokenStorageService()));
  }

  /// Determine the base URL based on the environment
  ///
  /// In development: http://localhost:8000 (your local backend)
  /// In production: https://api.yourdomain.com (your live server)
  ///
  /// Currently hardcoded to localhost for development.
  /// TODO: Make this configurable via environment variables or build flavors
  String _getBaseUrl() {
    // For now, all environments use localhost
    // In a real app, you'd check something like:
    // if (const String.fromEnvironment('ENV') == 'prod') {
    //   return 'https://api.yourdomain.com';
    // }
    return 'http://localhost:8000';
  }

  // ── HTTP METHODS ──
  // These are convenience methods that wrap Dio's methods
  // They make the API client easier to use

  /// GET request
  /// Used to fetch data (get user profile, list invoices, etc.)
  ///
  /// Example:
  /// ```dart
  /// var response = await apiClient.get('/auth/profile');
  /// ```
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.get(path, queryParameters: queryParameters, options: options);
  }

  /// POST request
  /// Used to create data (register, login, upload invoice, etc.)
  ///
  /// Example:
  /// ```dart
  /// var response = await apiClient.post(
  ///   '/auth/login',
  ///   data: {'email': 'user@example.com', 'password': '123456'},
  /// );
  /// ```
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.post(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// PUT request
  /// Used to update entire resources (update user profile, etc.)
  ///
  /// Example:
  /// ```dart
  /// var response = await apiClient.put(
  ///   '/invoices/123',
  ///   data: {'status': 'processed'},
  /// );
  /// ```
  Future<Response> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.put(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// DELETE request
  /// Used to remove data (delete invoice, etc.)
  ///
  /// Example:
  /// ```dart
  /// var response = await apiClient.delete('/invoices/123');
  /// ```
  Future<Response> delete(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.delete(path, queryParameters: queryParameters, options: options);
  }

  /// PATCH request
  /// Used to update partial resources (update one field, etc.)
  ///
  /// Example:
  /// ```dart
  /// var response = await apiClient.patch(
  ///   '/invoices/123',
  ///   data: {'status': 'reviewed'},
  /// );
  /// ```
  Future<Response> patch(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.patch(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// Upload file with progress tracking
  /// Used specifically for invoice uploads with progress bar
  ///
  /// Example:
  /// ```dart
  /// var response = await apiClient.upload(
  ///   '/invoices/upload',
  ///   file: File('/path/to/invoice.pdf'),
  ///   onProgress: (progress) => print('$progress%'),
  /// );
  /// ```
  ///
  /// Parameters:
  /// - [path]: API endpoint path
  /// - [file]: The file to upload
  /// - [onProgress]: Callback for progress updates (0-100)
  /// - [fields]: Additional form fields (metadata, etc.)
  Future<Response> upload(
    String path, {
    required String file,
    required void Function(int) onProgress,
    Map<String, String>? fields,
  }) async {
    // Create form data for multipart/form-data upload
    FormData formData = FormData.fromMap({
      if (fields != null) ...fields,
      'file': await MultipartFile.fromFile(
        file,
        filename: file.split('/').last,
      ),
    });

    return dio.post(
      path,
      data: formData,
      onSendProgress: (sent, total) {
        // Calculate percentage: (sent / total) * 100
        int progress = ((sent / total) * 100).toInt();
        onProgress(progress);
      },
    );
  }

  /// Reset the API client (useful for testing or logout)
  ///
  /// This clears all interceptors and resets Dio configuration
  void reset() {
    dio.interceptors.clear();
    _initializeDio();
  }
}
