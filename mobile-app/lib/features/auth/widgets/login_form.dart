import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/controllers/auth_controller.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';
import 'package:invoice_scanner/core/utils/password_validator.dart';

/// **LOGIN FORM WIDGET**
/// Handles user input, validation, and authentication with Riverpod integration
///
/// WHY CONSUMER STATEFUL?
/// - Form state (email, password) stored locally
/// - Password visibility toggle requires state
/// - Form validation needs to update UI
/// - Loading state and error handling via AuthController
class LoginForm extends ConsumerStatefulWidget {
  const LoginForm({super.key});

  @override
  ConsumerState<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends ConsumerState<LoginForm> {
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

  /// Error message to display
  String? _errorMessage;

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
    return PasswordValidator.validate(value);
  }

  // ============================================
  // LOGIN ACTION
  // ============================================

  Future<void> _handleLogin() async {
    // Step 1: Validate the form
    if (!_formKey.currentState!.validate()) {
      return; // Stop if validation fails
    }

    // Step 2: Clear previous error message
    setState(() => _errorMessage = null);

    // Step 3: Get input values
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    // Step 4: Call AuthController.login() via Riverpod
    try {
      await ref.read(authControllerProvider.notifier).login(email, password);

      // Step 5: Navigate to dashboard on success
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/dashboard');
      }
    } catch (error) {
      // Step 6: Handle errors and update state
      if (mounted) {
        setState(() {
          // Provide user-friendly error messages based on exception type
          if (error.toString().contains('401')) {
            _errorMessage = 'Invalid email or password';
          } else if (error.toString().contains('Connection')) {
            _errorMessage = 'Network error. Please check your internet.';
          } else {
            _errorMessage = 'Login failed. Please try again.';
          }
        });

        // Show error snackbar
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_errorMessage!),
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  // ============================================
  // UI BUILD
  // ============================================

  @override
  Widget build(BuildContext context) {
    // Watch the auth state to get loading status
    final authState = ref.watch(authControllerProvider);

    // Determine if we're currently loading
    final isLoading = authState.isLoading;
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
            enabled: !isLoading,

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
            enabled: !isLoading,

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
              onPressed: isLoading ? null : _handleLogin,

              child: isLoading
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
    // Get loading state from Riverpod provider
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: OutlinedButton.icon(
        onPressed: isLoading ? null : onPressed,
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
