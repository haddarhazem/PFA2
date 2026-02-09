import 'package:flutter/material.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';
import '../widgets/login_form.dart';

/// **LOGIN SCREEN**
/// This is the main container for the authentication flow
///
/// ARCHITECTURE BREAKDOWN:
/// - Stateless widget (no internal state management needed)
/// - Uses SafeArea to avoid notches/status bars
/// - Implements a scrollable layout for keyboard handling
/// - Delegates form logic to LoginForm widget (separation of concerns)
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Background color from your theme
      backgroundColor: AppColors.background,

      body: SafeArea(
        child: SingleChildScrollView(
          // Prevents overflow when keyboard appears
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ============================================
              // STEP 1: HEADER SECTION
              // ============================================
              _buildHeader(),

              const SizedBox(height: 48),

              // ============================================
              // STEP 2: LOGIN FORM (Delegated to separate widget)
              // ============================================
              const LoginForm(),

              const SizedBox(height: 24),

              // ============================================
              // STEP 3: FOOTER ACTIONS
              // ============================================
              _buildFooter(context),
            ],
          ),
        ),
      ),
    );
  }

  /// **HEADER SECTION**
  /// - Logo/Branding area
  /// - Welcome message
  /// - Subtitle
  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Logo placeholder - Replace with your actual logo
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.receipt_long, color: Colors.white, size: 32),
        ),

        const SizedBox(height: 32),

        // Welcome Title
        const Text(
          'Welcome Back',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
            height: 1.2,
          ),
        ),

        const SizedBox(height: 8),

        // Subtitle
        const Text(
          'Sign in to manage your expenses',
          style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  /// **FOOTER SECTION**
  /// - Forgot password link
  /// - Sign up prompt
  Widget _buildFooter(BuildContext context) {
    return Column(
      children: [
        // Forgot Password Link
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () {
              Navigator.pushNamed(context, '/forgot-password');
            },
            child: const Text(
              'Forgot Password?',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),

        const SizedBox(height: 32),

        // Sign Up Prompt
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              "Don't have an account? ",
              style: TextStyle(color: AppColors.textSecondary),
            ),
            TextButton(
              onPressed: () {
                Navigator.pushNamed(context, '/signup');
              },
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 0),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Sign Up',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
