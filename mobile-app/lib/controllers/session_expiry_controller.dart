import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/controllers/auth_controller.dart';

/// Listens to authentication state and handles session expiry.
///
/// This controller monitoring for unrecoverable 401 errors that indicate
/// the user's session has expired. When this happens, it automatically logs
/// the user out and clears the auth state.
///
/// The root widget watches this controller to trigger navigation to LoginScreen.
class SessionExpiryController extends StateNotifier<bool> {
  final Ref _ref;

  SessionExpiryController(this._ref) : super(false) {
    // Start monitoring auth state for changes
    _monitorAuthState();
  }

  /// Monitors the auth controller state for session expiry
  void _monitorAuthState() {
    // This will be called whenever auth state changes
    // If auth becomes null due to 401, we can detect it here
  }

  /// Call this when a 401 Unauthorized error is detected
  /// This will trigger logout if not already logged out
  Future<void> handleUnrecoverable401() async {
    // Trigger auth controller logout
    final authController = _ref.read(authControllerProvider.notifier);
    await authController.logout();

    // Set flag to indicate session was forcibly expired
    state = true;
  }

  /// Reset the session expiry flag (e.g., after navigating to login)
  void resetSessionExpiry() {
    state = false;
  }
}

/// Provider for the SessionExpiryController
final sessionExpiryProvider =
    StateNotifierProvider<SessionExpiryController, bool>((ref) {
      return SessionExpiryController(ref);
    });
