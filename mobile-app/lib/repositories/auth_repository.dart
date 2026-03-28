import 'package:dio/dio.dart';
import 'package:invoice_scanner/core/network/api_client.dart';
import 'package:invoice_scanner/models/auth_models.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';

/// Handles all authentication-related API calls and token management.
class AuthRepository {
  final ApiClient _apiClient;
  final TokenStorageService _tokenStorage;

  AuthRepository(this._apiClient, this._tokenStorage);

  /// Logs the user in and securely saves the resulting tokens
  Future<void> login(UserLogin credentials) async {
    try {
      final response = await _apiClient.post(
        '/api/v1/auth/login',
        data: credentials.toJson(),
      );

      if (response.statusCode == 200) {
        final tokenResponse = TokenResponse.fromJson(response.data);
        // Save the tokens so the Interceptors can use them
        await _tokenStorage.saveTokens(
          accessToken: tokenResponse.accessToken,
          refreshToken: tokenResponse.refreshToken,
        );
      } else if (response.statusCode == 401) {
        throw Exception('Invalid email or password');
      } else {
        throw Exception(response.data['detail'] ?? 'Login failed');
      }
    } on DioException catch (e) {
      throw Exception(e.message ?? 'Login failed');
    }
  }

  /// Registers a new user
  Future<void> register(UserCreate user) async {
    try {
      final response = await _apiClient.post(
        '/api/v1/auth/register',
        data: user.toJson(),
      );

      if (response.statusCode != 201) {
        // Extract validation error details if available
        if (response.data is Map && response.data['detail'] != null) {
          throw Exception(response.data['detail']);
        } else if (response.data is Map && response.data['message'] != null) {
          throw Exception(response.data['message']);
        } else if (response.data is List) {
          // Pydantic validation errors come as a list
          final errors = response.data as List;
          final errorMsgs = errors
              .map((e) => '${e['loc']?.last ?? 'field'}: ${e['msg']}')
              .join(', ');
          throw Exception('Validation error: $errorMsgs');
        }

        throw Exception(response.data['detail'] ?? 'Registration failed');
      }
    } on DioException catch (e) {
      throw Exception(e.message ?? 'Registration failed');
    }
  }

  /// Fetches the current authenticated user's profile
  Future<UserResponse> getCurrentUser() async {
    final response = await _apiClient.get('/api/v1/auth/me');

    if (response.statusCode == 200) {
      return UserResponse.fromJson(response.data);
    } else {
      throw Exception(
        response.data['detail'] ?? 'Failed to fetch user profile',
      );
    }
  }

  /// Logs the user out and clears the local tokens
  Future<void> logout() async {
    await _apiClient.post('/api/v1/auth/logout');
    await _tokenStorage.clearTokens();
  }
}
