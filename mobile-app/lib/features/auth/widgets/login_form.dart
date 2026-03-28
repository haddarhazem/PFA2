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
    print('🗑️  [DISPOSE] LoginForm disposing...');
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ============================================
  // VALIDATION LOGIC
  // ============================================

  /// Validates email format (simple check for login)
  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Enter email';
    }

    // Simple regex for email validation
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value)) {
      return 'Email incorrect';
    }

    return null; // No error
  }

  /// Validates password (simple check for login - detailed validation is for signup)
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Enter password';
    }
    // For login, just check if password is not empty
    // Detailed validation (8 chars, uppercase, etc) is only for signup
    return null;
  }

  // ============================================
  // LOGIN ACTION
  // ============================================

  Future<void> _handleLogin() async {
    // Step 1: Validate the form
    if (!_formKey.currentState!.validate()) {
      return; // Stop if validation fails
    }

    // Step 2: Get input values
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    // Step 3: Call AuthController.login() via Riverpod
    // The response (error or success) will be handled in build() via authState
    await ref.read(authControllerProvider.notifier).login(email, password);
  }

  @override
  Widget build(BuildContext context) {
    // Watch the auth state to get loading status
    final authState = ref.watch(authControllerProvider);

    // Determine if we're currently loading
    final isLoading = authState.isLoading;

    // Listen for auth state changes to handle navigation and errors
    ref.listen(authControllerProvider, (previous, next) {
      next.when(
        data: (user) {
          if (user != null) {
            // Clear error message on successful login
            setState(() => _errorMessage = null);
            Navigator.pushReplacementNamed(context, '/dashboard');
          }
        },
        error: (error, stackTrace) {
          // Extract error message
          final errorMsg = error.toString();
          String displayMessage = 'Login failed. Please try again.';

          if (errorMsg.contains('Invalid email or password') ||
              errorMsg.contains('401')) {
            displayMessage = 'Invalid email or password';
          } else if (errorMsg.contains('Connection')) {
            displayMessage = 'Network error. Please check your internet.';
          }

          setState(() => _errorMessage = displayMessage);
        },
        loading: () {
          // Clear error when starting a new login attempt
          setState(() => _errorMessage = null);
        },
      );
    });

    // Also check current state directly in case widget was recreated while error was active
    if (authState.hasError && _errorMessage == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          authState.when(
            data: (_) {},
            error: (error, _) {
              final errorMsg = error.toString();
              String displayMessage = 'Login failed. Please try again.';

              if (errorMsg.contains('Invalid email or password') ||
                  errorMsg.contains('401')) {
                displayMessage = 'Invalid email or password';
              } else if (errorMsg.contains('Connection')) {
                displayMessage = 'Network error. Please check your internet.';
              }

              setState(() => _errorMessage = displayMessage);
            },
            loading: () {},
          );
        }
      });
    }

    return Form(
      key: _formKey,
      child: Column(
        children: [
          // ============================================
          // ERROR MESSAGE DISPLAY
          // ============================================
          if (_errorMessage != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.error.withOpacity(0.1),
                border: Border.all(color: AppColors.error),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          if (_errorMessage != null) const SizedBox(height: 16),

          // ============================================
          // EMAIL INPUT
          // ============================================
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            enabled: !isLoading,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),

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
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),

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
