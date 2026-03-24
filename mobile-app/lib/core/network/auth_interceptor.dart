import 'package:dio/dio.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';

/// Interceptor to automatically attach the JWT access token to outbound requests.
class AuthInterceptor extends Interceptor {
  final TokenStorageService _tokenStorage;

  AuthInterceptor(this._tokenStorage);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Retrieve the access token securely
    final accessToken = await _tokenStorage.getAccessToken();

    // If token exists, inject it into the Authorization header
    if (accessToken != null && accessToken.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $accessToken';
    }

    // Continue with the modified request
    return handler.next(options);
  }
}
