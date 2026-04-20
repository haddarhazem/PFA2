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

  /// Gets user statistics (invoices, expenses, account age, last login)
  Future<UserStats> getStats() async {
    final response = await _apiClient.get('/api/v1/auth/me/stats');

    if (response.statusCode == 200) {
      return UserStats.fromJson(response.data);
    } else {
      throw Exception(
        response.data['detail'] ?? 'Failed to fetch user statistics',
      );
    }
  }

  /// Changes the user's password
  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    try {
      final request = ChangePasswordRequest(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );

      final response = await _apiClient.put(
        '/api/v1/auth/me/change-password',
        data: request.toJson(),
      );

      if (response.statusCode != 200) {
        if (response.data is Map && response.data['detail'] != null) {
          throw Exception(response.data['detail']);
        }
        throw Exception('Failed to change password');
      }
    } on DioException catch (e) {
      throw Exception(e.message ?? 'Failed to change password');
    }
  }

  /// Deletes the user's account (soft delete)
  Future<void> deleteAccount(String password) async {
    try {
      final request = DeleteAccountRequest(password: password);

      final response = await _apiClient.delete(
        '/api/v1/auth/me',
        data: request.toJson(),
      );

      if (response.statusCode == 200) {
        // Clear tokens on successful deletion
        await _tokenStorage.clearTokens();
      } else {
        if (response.data is Map && response.data['detail'] != null) {
          throw Exception(response.data['detail']);
        }
        throw Exception('Failed to delete account');
      }
    } on DioException catch (e) {
      throw Exception(e.message ?? 'Failed to delete account');
    }
  }

  /// Updates the user's profile information (first name, last name)
  /// For avatar uploads, use uploadAvatar() instead
  /// Note: Email cannot be changed after account creation
  Future<UserResponse> updateProfile({
    String? firstName,
    String? lastName,
  }) async {
    try {
      final request = UpdateProfileRequest(
        firstName: firstName,
        lastName: lastName,
      );

      final response = await _apiClient.put(
        '/api/v1/auth/me',
        data: request.toJson(),
      );

      if (response.statusCode == 200) {
        return UserResponse.fromJson(response.data);
      } else {
        if (response.data is Map && response.data['detail'] != null) {
          throw Exception(response.data['detail']);
        }
        throw Exception('Failed to update profile');
      }
    } on DioException catch (e) {
      throw Exception(e.message ?? 'Failed to update profile');
    }
  }

  /// Uploads user avatar (JPEG or PNG) via multipart form-data
  /// This is a separate endpoint from profile updates
  Future<UserResponse> uploadAvatar(String filePath) async {
    try {
      // Create multipart form data with the avatar file
      final formData = FormData.fromMap({
        'avatar_file': await MultipartFile.fromFile(
          filePath,
          contentType: DioMediaType.parse(_getContentType(filePath)),
        ),
      });

      final response = await _apiClient.post(
        '/api/v1/auth/me/avatar',
        data: formData,
      );

      if (response.statusCode == 200) {
        return UserResponse.fromJson(response.data);
      } else {
        if (response.data is Map && response.data['detail'] != null) {
          throw Exception(response.data['detail']);
        }
        throw Exception('Failed to upload avatar');
      }
    } on DioException catch (e) {
      throw Exception(e.message ?? 'Failed to upload avatar');
    }
  }

  /// Determines content type from file path extension
  String _getContentType(String filePath) {
    if (filePath.toLowerCase().endsWith('.png')) {
      return 'image/png';
    }
    return 'image/jpeg'; // Default to JPEG
  }
}
