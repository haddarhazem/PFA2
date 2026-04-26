import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/network/api_client.dart';
import 'package:invoice_scanner/core/providers/app_providers.dart';

/// Fetches the user statistics including the new status breakdown
final profileStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  final tokenStorage = ref.read(tokenStorageProvider);
  final apiClient = ApiClient(tokenStorage);

  final response = await apiClient.get('/api/v1/auth/me/stats');
  if (response.statusCode == 200) {
    return response.data as Map<String, dynamic>;
  } else {
    throw Exception('Failed to load profile statistics');
  }
});

/// Provides methods for the profile settings actions
final profileActionsProvider = Provider((ref) {
  final tokenStorage = ref.read(tokenStorageProvider);
  return ProfileActions(ApiClient(tokenStorage));
});

class ProfileActions {
  final ApiClient _apiClient;

  ProfileActions(this._apiClient);

  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    final response = await _apiClient.put(
      '/api/v1/auth/me/change-password',
      data: {'current_password': currentPassword, 'new_password': newPassword},
    );

    if (response.statusCode != 200) {
      throw Exception(response.data['detail'] ?? 'Failed to change password');
    }
  }

  Future<void> deleteAccount(String password) async {
    final response = await _apiClient.delete(
      '/api/v1/auth/me',
      data: {'password': password},
    );

    if (response.statusCode != 200) {
      throw Exception(response.data['detail'] ?? 'Failed to delete account');
    }
  }
}
