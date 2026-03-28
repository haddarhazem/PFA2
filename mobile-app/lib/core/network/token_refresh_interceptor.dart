import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';

/// Interceptor to automatically refresh the JWT access token when it expires.
///
/// How it works:
/// 1. When a 401 status code is received (token expired)
/// 2. Grab the refresh token from secure storage
/// 3. Call POST /api/v1/auth/refresh with the refresh token
/// 4. If refresh succeeds: save new tokens and retry the original request
/// 5. If refresh fails: clear all tokens (user must log in again)
///
/// Improvements in this version:
/// - Prevents infinite refresh loops with _isRefreshing flag
/// - Queues pending requests during refresh operation
/// - Clear tokens on refresh failure so UI can redirect to login
/// - Response interceptor to catch 401 responses
class TokenRefreshInterceptor extends Interceptor {
  final Dio _dio;
  final TokenStorageService _tokenStorage;
  final VoidCallback? _onSessionExpiry;

  // Flag to prevent infinite refresh loops
  bool _isRefreshing = false;
  final List<DioException> _pendingRequests = [];

  TokenRefreshInterceptor(
    this._dio,
    this._tokenStorage, {
    VoidCallback? onSessionExpiry,
  }) : _onSessionExpiry = onSessionExpiry;

  @override
  Future<void> onResponse(
    Response response,
    ResponseInterceptorHandler handler,
  ) async {
    // Check if we got a 401 response (token expired)
    if (response.statusCode == 401) {
      debugPrint('🔄 Token expired (401), attempting refresh...');

      // Convert the response to a DioException so onError handles it
      final dioException = DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
      );

      return onError(dioException, ErrorInterceptorHandler());
    }

    return handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    // Check if the error is 401 Unauthorized (Token Expired)
    if (err.response?.statusCode == 401) {
      debugPrint('🔄 Handling 401 error, attempting token refresh...');

      // If we're already refreshing, queue this request and wait
      if (_isRefreshing) {
        debugPrint('⏳ Already refreshing, queueing request...');
        _pendingRequests.add(err);
        return;
      }

      final refreshToken = await _tokenStorage.getRefreshToken();
      debugPrint(
        '🔑 Retrieved refresh token: ${refreshToken?.substring(0, 10)}...',
      );

      // If we don't have a refresh token, we can't do anything. Pass the error.
      if (refreshToken == null || refreshToken.isEmpty) {
        debugPrint('❌ No refresh token available');
        return handler.next(err);
      }

      try {
        _isRefreshing = true;

        // Create a temporary, clean Dio instance to avoid infinite loops
        // if the refresh token itself is also expired.
        final refreshDio = Dio(
          BaseOptions(baseUrl: err.requestOptions.baseUrl),
        );

        debugPrint('🌐 Calling /api/v1/auth/refresh...');

        // Hit the refresh endpoint
        final response = await refreshDio.post(
          '/api/v1/auth/refresh',
          data: {'refresh_token': refreshToken},
        );

        debugPrint('📋 Refresh response status: ${response.statusCode}');

        if (response.statusCode == 200) {
          final newAccessToken = response.data['access_token'];

          debugPrint('✅ Token refresh successful!');

          // Backend only returns access_token, keep the existing refresh_token
          // Get the old refresh token from storage
          final existingRefreshToken = await _tokenStorage.getRefreshToken();

          // Save the new access token with the existing refresh token
          if (existingRefreshToken != null) {
            await _tokenStorage.saveTokens(
              accessToken: newAccessToken,
              refreshToken: existingRefreshToken,
            );
          } else {
            // If no refresh token exists, just save access token
            debugPrint('⚠️ No existing refresh token found');
          }

          // Update the failed request with the fresh access token
          err.requestOptions.headers['Authorization'] =
              'Bearer $newAccessToken';

          debugPrint('🔁 Retrying original request...');

          // Retry the original request that failed
          final retriedResponse = await _dio.fetch(err.requestOptions);

          // Process any pending requests that were queued during the refresh
          _isRefreshing = false;
          debugPrint(
            '📤 Processing ${_pendingRequests.length} pending requests...',
          );

          for (final pendingErr in _pendingRequests) {
            pendingErr.requestOptions.headers['Authorization'] =
                'Bearer $newAccessToken';
            try {
              await _dio.fetch(pendingErr.requestOptions);
              // Retry was successful
              await Future.delayed(Duration.zero);
            } catch (e) {
              // Pending request also failed, pass the error
              debugPrint('❌ Pending request failed: $e');
            }
          }
          _pendingRequests.clear();

          return handler.resolve(retriedResponse);
        } else {
          debugPrint(
            '❌ Token refresh failed with status ${response.statusCode}',
          );
          // Refresh failed - clear tokens and notify app
          await _tokenStorage.clearTokens();
          _onSessionExpiry?.call();
        }
      } catch (e) {
        debugPrint('❌ Token refresh error: $e');

        // If the refresh request itself fails (e.g., refresh token is expired),
        // clear the storage so the user is forced to log in again.
        // The UI layer should listen to auth state and redirect to login.
        await _tokenStorage.clearTokens();

        // Notify the app that session has expired
        _onSessionExpiry?.call();

        _isRefreshing = false;
        _pendingRequests.clear();
      }
    }
    // For any other error (or if refresh failed), pass the error along
    return handler.next(err);
  }
}
