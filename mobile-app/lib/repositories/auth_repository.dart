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
    } else {
      throw Exception(response.data['detail'] ?? 'Login failed');
    }
  }

  /// Registers a new user
  Future<void> register(UserCreate user) async {
    final response = await _apiClient.post(
      '/api/v1/auth/register',
      data: user.toJson(),
    );

    if (response.statusCode != 201) {
      throw Exception(response.data['detail'] ?? 'Registration failed');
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
