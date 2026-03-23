import 'package:flutter/material.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';

/// **LOGIN FORM WIDGET**
/// Handles user input, validation, and authentication
///
/// WHY STATEFUL?
/// - We need to track form state (email, password)
/// - Password visibility toggle requires state
/// - Form validation needs to update UI
/// - Loading state during API calls
class LoginForm extends StatefulWidget {
  const LoginForm({super.key});

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  // ============================================
  // STATE VARIABLES
  // ============================================

  /// Form key for validation
  final _formKey = GlobalKey<FormState>();

  /// Text controllers to read input values
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  /// Toggle password visibility
  bool _obscurePassword = true;

  /// Loading state during login API call
  bool _isLoading = false;

  // ============================================
  // CLEANUP
  // ============================================
  @override
  void dispose() {
    // IMPORTANT: Always dispose controllers to prevent memory leaks
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ============================================
  // VALIDATION LOGIC
  // ============================================

  /// Validates email format
  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Email is required';
    }

    // Simple regex for email validation
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value)) {
      return 'Enter a valid email';
    }

    return null; // No error
  }

  /// Validates password
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }

    if (value.length < 6) {
      return 'Password must be at least 6 characters';
    }

    return null; // No error
  }

  // ============================================
  // LOGIN ACTION
  // ============================================

  Future<void> _handleLogin() async {
    // Step 1: Validate the form
    if (!_formKey.currentState!.validate()) {
      return; // Stop if validation fails
    }

    // Step 2: Show loading state
    setState(() => _isLoading = true);

    try {
      // Step 3: Get input values
      // final email = _emailController.text.trim();
      // final password = _passwordController.text;

      // TODO: Replace with your actual API call
      // Example:
      // await authService.login(email, password);

      // Simulating API call
      await Future.delayed(const Duration(seconds: 2));

      // Step 4: Navigate to dashboard on success
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/dashboard');
      }
    } catch (error) {
      // Step 5: Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Login failed: $error'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      // Step 6: Hide loading state
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // ============================================
  // UI BUILD
  // ============================================

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          // ============================================
          // EMAIL INPUT
          // ============================================
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            enabled: !_isLoading,

            // Styling (uses your app_theme.dart automatically)
            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'you@example.com',
              prefixIcon: Icon(Icons.email_outlined),
            ),

            // Validation
            validator: _validateEmail,
          ),

          const SizedBox(height: 16),

          // ============================================
          // PASSWORD INPUT
          // ============================================
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            enabled: !_isLoading,

            // Auto-submit on "Done" button
            onFieldSubmitted: (_) => _handleLogin(),

            decoration: InputDecoration(
              labelText: 'Password',
              hintText: 'Enter your password',
              prefixIcon: const Icon(Icons.lock_outline),

              // Toggle visibility button
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off : Icons.visibility,
                  color: AppColors.textSecondary,
                ),
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
              ),
            ),

            validator: _validatePassword,
          ),

          const SizedBox(height: 32),

          // ============================================
          // LOGIN BUTTON
          // ============================================
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _handleLogin,

              child: _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : const Text('Sign In'),
            ),
          ),

          const SizedBox(height: 24),

          // ============================================
          // DIVIDER WITH TEXT
          // ============================================
          Row(
            children: [
              const Expanded(child: Divider(color: AppColors.border)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'OR',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Expanded(child: Divider(color: AppColors.border)),
            ],
          ),

          const SizedBox(height: 24),

          // ============================================
          // SOCIAL LOGIN BUTTONS (Optional)
          // ============================================
          _buildSocialLoginButton(
            icon: Icons.g_mobiledata,
            label: 'Continue with Google',
            onPressed: () {
              // TODO: Implement Google Sign-In
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Google Sign-In coming soon!')),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Reusable social login button
  Widget _buildSocialLoginButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: OutlinedButton.icon(
        onPressed: _isLoading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: Icon(icon, color: AppColors.textPrimary),
        label: Text(
          label,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
