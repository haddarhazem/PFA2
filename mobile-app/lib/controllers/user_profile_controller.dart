import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/providers/app_providers.dart';
import 'package:invoice_scanner/models/auth_models.dart';

/// Represents the overall profile state
class ProfileState {
  final UserStats? stats;
  final bool isLoadingStats;
  final String? statsError;
  final String? updateMessage;
  final bool isUpdating;

  ProfileState({
    this.stats,
    this.isLoadingStats = false,
    this.statsError,
    this.updateMessage,
    this.isUpdating = false,
  });

  ProfileState copyWith({
    UserStats? stats,
    bool? isLoadingStats,
    String? statsError,
    String? updateMessage,
    bool? isUpdating,
  }) {
    return ProfileState(
      stats: stats ?? this.stats,
      isLoadingStats: isLoadingStats ?? this.isLoadingStats,
      statsError: statsError ?? this.statsError,
      updateMessage: updateMessage ?? this.updateMessage,
      isUpdating: isUpdating ?? this.isUpdating,
    );
  }
}

/// Manages user profile operations (stats, password change, account deletion)
class UserProfileController extends StateNotifier<ProfileState> {
  UserProfileController(this._authRepository) : super(ProfileState());

  final dynamic _authRepository;

  /// Load user statistics from API
  Future<void> loadStats() async {
    state = state.copyWith(isLoadingStats: true, statsError: null);

    try {
      final stats = await _authRepository.getStats();
      state = state.copyWith(stats: stats, isLoadingStats: false);
      print('✅ Successfully loaded stats: $stats');
    } catch (e) {
      final errorMsg = e.toString().replaceFirst('Exception: ', '');
      print('❌ Failed to load stats: $errorMsg');
      state = state.copyWith(isLoadingStats: false, statsError: errorMsg);
    }
  }

  /// Change user password
  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    state = state.copyWith(isUpdating: true, updateMessage: null);

    try {
      await _authRepository.changePassword(currentPassword, newPassword);
      state = state.copyWith(
        isUpdating: false,
        updateMessage: 'Password changed successfully',
      );
      // Clear message after 3 seconds
      Future.delayed(Duration(seconds: 3), () {
        state = state.copyWith(updateMessage: null);
      });
    } catch (e) {
      state = state.copyWith(
        isUpdating: false,
        updateMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  /// Delete user account (soft delete on backend)
  Future<void> deleteAccount(String password) async {
    state = state.copyWith(isUpdating: true, updateMessage: null);

    try {
      await _authRepository.deleteAccount(password);
      state = state.copyWith(
        isUpdating: false,
        updateMessage: 'Account deleted successfully',
      );
    } catch (e) {
      state = state.copyWith(
        isUpdating: false,
        updateMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  /// Refresh the stats (called when profile is updated)
  Future<void> refreshStats() async {
    await loadStats();
  }

  /// Clear any error or success messages
  void clearMessage() {
    state = state.copyWith(updateMessage: null);
  }
}

/// Provider for UserProfileController
final userProfileControllerProvider =
    StateNotifierProvider<UserProfileController, ProfileState>((ref) {
      final authRepository = ref.watch(authRepositoryProvider);
      return UserProfileController(authRepository);
    });
