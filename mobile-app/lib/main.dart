import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:invoice_scanner/core/theme/app_theme.dart';
import 'package:invoice_scanner/features/auth/screens/login_screen.dart';
import 'package:invoice_scanner/features/auth/screens/signup_screen.dart';
import 'package:invoice_scanner/features/auth/screens/forgot_password_screen.dart';
import 'features/dashboard/screens/dashboard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/controllers/auth_controller.dart';
import 'package:invoice_scanner/core/providers/app_providers.dart';
import 'package:invoice_scanner/services/push_notification_service.dart';

void main() async {
  // Ensures Flutter is initialized before native plugins
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase is only used for push notifications (FCM) and is configured for
  // Android only. The web build (used to test the UI in a browser) runs
  // without it, so dashboard updates there rely on manual refresh.
  if (!kIsWeb) {
    await Firebase.initializeApp();
  }

  // Create a ProviderContainer to initialize our services before the app runs
  final container = ProviderContainer();

  // Initialize the Push Notification Service (Android only)
  if (!kIsWeb) {
    try {
      await container.read(pushNotificationServiceProvider).init();
    } catch (e) {
      debugPrint('⚠️ Non-fatal error during PushNotificationService init: $e');
    }
  }

  runApp(
    UncontrolledProviderScope(container: container, child: const InvoiceApp()),
  );
}

class InvoiceApp extends ConsumerStatefulWidget {
  const InvoiceApp({super.key});

  @override
  ConsumerState<InvoiceApp> createState() => _InvoiceAppState();
}

class _InvoiceAppState extends ConsumerState<InvoiceApp> {
  late bool _isInitialized;

  @override
  void initState() {
    super.initState();
    _isInitialized = false;
  }

  @override
  Widget build(BuildContext context) {
    // Initialize the app (sets up session expiry callback)
    ref.watch(appInitializationProvider);

    // Watch the auth controller to determine route based on auth state
    final authState = ref.watch(authControllerProvider);

    // Listen for auth state changes and handle session expiry
    ref.listen<AsyncValue<dynamic>>(authControllerProvider, (previous, next) {
      // If we transition from authenticated to unauthenticated/error,
      // it means session expired or user was logged out
      if (previous != null &&
          previous.maybeWhen(
            data: (user) => user != null,
            orElse: () => false,
          )) {
        next.maybeWhen(
          data: (user) {
            if (user == null) {
              // Session expired - navigate to login and pop all routes
              _handleSessionExpiry(context, ref);
            }
          },
          error: (error, stackTrace) {
            // Error occurred - clear navigation stack and go to login
            _handleSessionExpiry(context, ref);
          },
          orElse: () {},
        );
      }
    });

    // Mark initialization complete once we get the first non-loading state
    if (!_isInitialized) {
      authState.maybeWhen(
        data: (user) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _isInitialized = true);
          });
        },
        error: (error, stackTrace) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _isInitialized = true);
          });
        },
        orElse: () {},
      );
    }

    return MaterialApp(
      title: 'Invoice Scanner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      navigatorKey:
          _navigatorKey, // Add global navigator key for programmatic nav
      // ============================================
      // ROUTING SETUP
      // ============================================
      // Build home screen - don't recreate LoginScreen during login operations
      home: authState.when(
        // Show loading screen only on app startup (before initialization)
        loading: () {
          if (_isInitialized) {
            // App already initialized, show the current screen
            // (don't show loading during login/signup operations)
            return const LoginScreen();
          } else {
            // First app startup, show loading
            return const _LoadingScreen();
          }
        },

        // User is authenticated - show dashboard
        data: (user) {
          if (user != null) {
            return const DashboardScreen();
          } else {
            // User is unauthenticated - show login
            return const LoginScreen();
          }
        },

        // Error occurred during auth check - show login screen
        error: (error, stackTrace) {
          return const LoginScreen();
        },
      ),

      // Named routes for programmatic navigation
      routes: {
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
        '/forgot-password': (context) => const ForgotPasswordScreen(),
        '/dashboard': (context) => const DashboardScreen(),
      },
    );
  }

  /// Handle session expiry: clear navigation stack and redirect to login
  void _handleSessionExpiry(BuildContext context, WidgetRef ref) {
    // Use global navigator key to pop all routes and push login
    if (_navigatorKey.currentState != null) {
      _navigatorKey.currentState!.popUntil((route) => false);
      _navigatorKey.currentState!.pushNamed('/login');
    }
  }
}

/// Global navigator key for programmatic navigation from anywhere in the app
final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

/// Loading screen shown during initial auth check
class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
