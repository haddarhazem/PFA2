import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/providers/app_providers.dart';
import 'package:invoice_scanner/models/auth_models.dart';

/// Manages the authentication state of the application.
/// State is [AsyncValue<UserResponse?>]:
/// - AsyncData(UserResponse): User is authenticated
/// - AsyncData(null): User is unauthenticated
/// - AsyncLoading: App is checking status or authenticating
/// - AsyncError: Authentication failed
///
/// **Session Expiry Handling:**
/// When a 401 Unauthorized occurs that cannot be recovered (refresh token expired),
/// the TokenRefreshInterceptor clears the stored tokens. This controller listens
/// to token storage changes and automatically logs out the user, triggering
/// the global session expiry redirect to LoginScreen.
class AuthController extends AsyncNotifier<UserResponse?> {
  @override
  Future<UserResponse?> build() async {
    // Listen to token storage changes - if tokens are cleared by the interceptor,
    // we need to invalidate this provider and return null (logged out state)
    final tokenStorage = ref.watch(tokenStorageProvider);

    // This will invalidate the provider when token storage changes
    await tokenStorage.hasToken();
    final authRepo = ref.read(authRepositoryProvider);

    final hasToken = await tokenStorage.hasToken();
    if (!hasToken) {
      return null; // Clearly unauthenticated
    }

    try {
      // Attempt to fetch current user to verify token validity
      // (Our network interceptors will automatically handle refresh if needed)
      return await authRepo.getCurrentUser();
    } catch (e) {
      // If fetching user fails, tokens are completely invalid or expired.
      // Clear storage to force a clean unauthenticated state.
      await authRepo.logout();
      return null;
    }
  }

  /// Logs the user in and updates the state
  Future<void> login(String email, String password) async {
    state = const AsyncValue.loading();

    state = await AsyncValue.guard(() async {
      final authRepo = ref.read(authRepositoryProvider);
      await authRepo.login(UserLogin(email: email, password: password));

      // Fetch and return the newly authenticated user profile
      return await authRepo.getCurrentUser();
    });
  }

  /// Registers a new user and automatically logs them in
  Future<void> register(UserCreate user) async {
    state = const AsyncValue.loading();

    state = await AsyncValue.guard(() async {
      final authRepo = ref.read(authRepositoryProvider);
      await authRepo.register(user);
      await authRepo.login(
        UserLogin(email: user.email, password: user.password),
      );
      return await authRepo.getCurrentUser();
    });
  }

  /// Logs the user out and clears the state
  Future<void> logout() async {
    state = const AsyncValue.loading();
    final authRepo = ref.read(authRepositoryProvider);
    await authRepo.logout();
    state = const AsyncValue.data(null); // Return to unauthenticated
  }

  /// Called when session expires due to unrecoverable 401
  /// This is triggered by the global session expiry listener in main.dart
  Future<void> handleSessionExpiry() async {
    final authRepo = ref.read(authRepositoryProvider);
    try {
      await authRepo.logout();
    } catch (e) {
      // Silently catch errors during logout in session expiry
    }
    state = const AsyncValue.data(null);
  }

  /// Updates the user's profile information (first name, last name)
  /// For avatar uploads, use uploadAvatar() instead
  /// Note: Email cannot be changed after account creation
  Future<void> updateProfile({String? firstName, String? lastName}) async {
    state = await AsyncValue.guard(() async {
      final authRepo = ref.read(authRepositoryProvider);
      return await authRepo.updateProfile(
        firstName: firstName,
        lastName: lastName,
      );
    });
  }

  /// Uploads user avatar (JPEG or PNG) via multipart form-data
  /// This is a separate operation from profile updates
  Future<void> uploadAvatar(String filePath) async {
    state = await AsyncValue.guard(() async {
      final authRepo = ref.read(authRepositoryProvider);
      return await authRepo.uploadAvatar(filePath);
    });
  }
}

/// Global provider for the AuthController
final authControllerProvider =
    AsyncNotifierProvider<AuthController, UserResponse?>(() {
      return AuthController();
    });
