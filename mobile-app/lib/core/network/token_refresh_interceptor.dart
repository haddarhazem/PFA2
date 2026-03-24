import 'package:dio/dio.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';

/// Interceptor to automatically refresh the JWT access token when it expires.
class TokenRefreshInterceptor extends Interceptor {
  final Dio _dio;
  final TokenStorageService _tokenStorage;

  TokenRefreshInterceptor(this._dio, this._tokenStorage);

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    // Check if the error is 401 Unauthorized (Token Expired)
    if (err.response?.statusCode == 401) {
      final refreshToken = await _tokenStorage.getRefreshToken();

      // If we don't have a refresh token, we can't do anything. Pass the error.
      if (refreshToken == null || refreshToken.isEmpty) {
        return handler.next(err);
      }

      try {
        // Create a temporary, clean Dio instance to avoid infinite loops
        // if the refresh token itself is also expired.
        final refreshDio = Dio(
          BaseOptions(baseUrl: err.requestOptions.baseUrl),
        );

        // Hit the refresh endpoint
        final response = await refreshDio.post(
          '/api/v1/auth/refresh',
          data: {'refresh_token': refreshToken},
        );

        if (response.statusCode == 200) {
          final newAccessToken = response.data['access_token'];
          final newRefreshToken = response.data['refresh_token'];

          // Save the new tokens securely
          await _tokenStorage.saveTokens(
            accessToken: newAccessToken,
            refreshToken: newRefreshToken,
          );

          // Update the failed request with the fresh access token
          err.requestOptions.headers['Authorization'] =
              'Bearer $newAccessToken';

          // Retry the original request that failed
          final retriedResponse = await _dio.fetch(err.requestOptions);
          return handler.resolve(retriedResponse);
        }
      } catch (e) {
        // If the refresh request itself fails (e.g., refresh token is expired),
        // clear the storage so the user is forced to log in again.
        await _tokenStorage.clearTokens();
      }
    }
    // For any other error (or if refresh failed), pass the error along
    return handler.next(err);
  }
}
