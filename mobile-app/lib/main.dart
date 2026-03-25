import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:invoice_scanner/core/theme/app_theme.dart';
import 'package:invoice_scanner/features/auth/screens/login_screen.dart';
import 'package:invoice_scanner/features/auth/screens/signup_screen.dart';
import 'package:invoice_scanner/features/auth/screens/forgot_password_screen.dart';
import 'features/dashboard/screens/dashboard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/controllers/auth_controller.dart';

// Added async and Firebase initialization
void main() async {
  // Ensures Flutter is initialized before Firebase
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase with auto-generated config
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const ProviderScope(child: InvoiceApp()));
}

class InvoiceApp extends ConsumerWidget {
  const InvoiceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

    return MaterialApp(
      title: 'Invoice Scanner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      navigatorKey:
          _navigatorKey, // Add global navigator key for programmatic nav
      // ============================================
      // ROUTING SETUP
      // ============================================
      // Dynamically set home based on auth state
      home: authState.when(
        // User is loading (checking startup auth status)
        loading: () => const _LoadingScreen(),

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
