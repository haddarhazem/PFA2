import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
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
/// Why accept TokenStorageService as parameter?
/// - Allows Riverpod to inject the same instance everywhere
/// - Avoids creating duplicate TokenStorageService instances
/// - Makes testing easier with mock storage
///
/// Usage:
/// ```dart
/// final client = ApiClient(tokenStorageService);
/// var response = await client.get('/auth/profile');
/// var loginResponse = await client.post('/auth/login', data: {'email': '...', 'password': '...'});
/// ```
class ApiClient {
  // Static instance - holds the one and only ApiClient object
  static ApiClient? _instance;

  // The actual Dio instance that makes HTTP requests
  late Dio dio;

  // Store the token storage service for potential reuse
  final TokenStorageService _tokenStorage;

  // Private constructor - prevents anyone from doing 'new ApiClient()'
  ApiClient._internal(this._tokenStorage) {
    _initializeDio();
  }

  // Factory constructor - returns the singleton instance
  // Requires tokenStorage parameter to ensure proper dependency injection
  factory ApiClient(TokenStorageService tokenStorage) {
    _instance ??= ApiClient._internal(tokenStorage);
    return _instance!;
  }

  /// Reset the singleton (useful for testing)
  static void reset() {
    _instance = null;
  }

  /// Initialize Dio with configuration
  /// This runs once when the ApiClient is first created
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
        // Exception: 401 is treated as an error so it safely triggers TokenRefreshInterceptor
        validateStatus: (status) => status != null && status != 401,
      ),
    );

    // Add Authentication Interceptor (Injects Bearer token into requests)
    // Uses the injected TokenStorageService to read tokens
    dio.interceptors.add(AuthInterceptor(_tokenStorage));

    // Add Token Refresh Interceptor (Handles 401 errors and refreshes tokens)
    // Uses the injected TokenStorageService to manage token updates
    dio.interceptors.add(TokenRefreshInterceptor(dio, _tokenStorage));
  }

  /// Determine the base URL based on the environment
  /// EASY TO SWITCH: Just change the return value below
  /// - For LOCAL testing (Android Emulator): return 'http://10.0.2.2:8000';
  /// - For PRODUCTION: return 'https://invoicesapp.software';
  String _getBaseUrl() {
    // ========== SWITCH HERE ==========
    // Change this to test locally vs production

    // FOR PRODUCTION - connects to live server
    return 'https://invoicesapp.software';

    // FOR LOCAL TESTING - Android emulator uses 10.0.2.2 to reach host machine
    // return 'http://10.0.2.2:8000';

    // ================================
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
  /// Used to remove data (delete invoice, delete account, etc.)
  ///
  /// Example:
  /// ```dart
  /// var response = await apiClient.delete('/invoices/123');
  /// ```
  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.delete(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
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
    List<int>? bytes,
  }) async {
    // On web there is no file system path: the picker hands over the bytes,
    // and [file] is just the original filename.
    final filename = file.split('/').last;
    FormData formData = FormData.fromMap({
      if (fields != null) ...fields,
      'file': bytes != null
          ? MultipartFile.fromBytes(bytes, filename: filename)
          : await MultipartFile.fromFile(file, filename: filename),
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

  /// Reset Dio configuration (clears interceptors and reinitializes)
  /// Useful for logout or testing
  ///
  /// Note: This is different from the static reset() which resets the singleton instance
  void resetConfiguration() {
    dio.interceptors.clear();
    _initializeDio();
  }

  /// Set the session expiry callback that will be called when refresh fails
  /// This allows the token refresh interceptor to notify the app of session expiry
  void setOnSessionExpiry(VoidCallback callback) {
    // Find and update the TokenRefreshInterceptor with the callback
    for (int i = 0; i < dio.interceptors.length; i++) {
      if (dio.interceptors[i] is TokenRefreshInterceptor) {
        dio.interceptors[i] = TokenRefreshInterceptor(
          dio,
          _tokenStorage,
          onSessionExpiry: callback,
        );
        break;
      }
    }
  }
}
