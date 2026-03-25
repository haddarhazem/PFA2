import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/controllers/auth_controller.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';
import 'package:invoice_scanner/core/utils/password_validator.dart';
import 'package:invoice_scanner/models/auth_models.dart';

/// **SIGN UP FORM WIDGET**
/// Handles new user registration with Riverpod integration
///
/// FIELDS:
/// - Full Name (split into firstName and lastName)
/// - Email
/// - Password
/// - Confirm Password
class SignupForm extends ConsumerStatefulWidget {
  const SignupForm({super.key});

  @override
  ConsumerState<SignupForm> createState() => _SignupFormState();
}

class _SignupFormState extends ConsumerState<SignupForm> {
  // ============================================
  // STATE VARIABLES
  // ============================================

  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreeToTerms = false; // Terms and conditions checkbox

  /// Error message to display
  String? _errorMessage;

  // ============================================
  // CLEANUP
  // ============================================

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ============================================
  // VALIDATION
  // ============================================

  String? _validateName(String? value) {
    if (value == null || value.isEmpty) {
      return 'Name is required';
    }

    if (value.length < 2) {
      return 'Name must be at least 2 characters';
    }

    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Email is required';
    }

    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value)) {
      return 'Enter a valid email';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    return PasswordValidator.validate(value);
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }

    if (value != _passwordController.text) {
      return 'Passwords do not match';
    }

    return null;
  }

  // ============================================
  // SIGNUP ACTION
  // ============================================

  Future<void> _handleSignup() async {
    // Check terms and conditions first
    if (!_agreeToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept the terms and conditions'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    // Validate form
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Clear previous error message
    setState(() => _errorMessage = null);

    // Get input values
    final fullName = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    // Split full name into first and last name
    final nameParts = fullName.split(' ');
    final firstName = nameParts[0];
    final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';

    // Create UserCreate object
    final userCreate = UserCreate(
      email: email,
      password: password,
      firstName: firstName,
      lastName: lastName,
    );

    // Call AuthController.register() via Riverpod
    try {
      await ref.read(authControllerProvider.notifier).register(userCreate);

      // Navigate to dashboard on success
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/dashboard');
      }
    } catch (error) {
      // Handle errors and update state
      if (mounted) {
        setState(() {
          // Provide user-friendly error messages based on exception type
          if (error.toString().contains('409')) {
            _errorMessage =
                'Email already exists. Please use a different email or try logging in.';
          } else if (error.toString().contains('Connection')) {
            _errorMessage = 'Network error. Please check your internet.';
          } else if (error.toString().contains('Validation')) {
            _errorMessage = 'Please check your input and try again.';
          } else {
            _errorMessage = 'Registration failed. Please try again.';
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
          // FULL NAME INPUT
          // ============================================
          TextFormField(
            controller: _nameController,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            enabled: !isLoading,
            textCapitalization: TextCapitalization.words,

            decoration: const InputDecoration(
              labelText: 'Full Name',
              hintText: 'John Doe',
              prefixIcon: Icon(Icons.person_outline),
            ),

            validator: _validateName,
          ),

          const SizedBox(height: 16),

          // ============================================
          // EMAIL INPUT
          // ============================================
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            enabled: !isLoading,

            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'you@example.com',
              prefixIcon: Icon(Icons.email_outlined),
            ),

            validator: _validateEmail,
          ),

          const SizedBox(height: 16),

          // ============================================
          // PASSWORD INPUT
          // ============================================
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.next,
            enabled: !isLoading,

            decoration: InputDecoration(
              labelText: 'Password',
              hintText: 'At least 8 characters',
              prefixIcon: const Icon(Icons.lock_outline),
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

          const SizedBox(height: 16),

          // ============================================
          // CONFIRM PASSWORD INPUT
          // ============================================
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirmPassword,
            textInputAction: TextInputAction.done,
            enabled: !isLoading,

            onFieldSubmitted: (_) => _handleSignup(),

            decoration: InputDecoration(
              labelText: 'Confirm Password',
              hintText: 'Re-enter your password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility_off
                      : Icons.visibility,
                  color: AppColors.textSecondary,
                ),
                onPressed: () {
                  setState(
                    () => _obscureConfirmPassword = !_obscureConfirmPassword,
                  );
                },
              ),
            ),

            validator: _validateConfirmPassword,
          ),

          const SizedBox(height: 24),

          // ============================================
          // TERMS AND CONDITIONS CHECKBOX
          // ============================================
          Row(
            children: [
              Checkbox(
                value: _agreeToTerms,
                onChanged: isLoading
                    ? null
                    : (value) {
                        setState(() => _agreeToTerms = value ?? false);
                      },
                activeColor: AppColors.primary,
              ),
              Expanded(
                child: GestureDetector(
                  onTap: isLoading
                      ? null
                      : () {
                          setState(() => _agreeToTerms = !_agreeToTerms);
                        },
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                      children: [
                        const TextSpan(text: 'I agree to the '),
                        TextSpan(
                          text: 'Terms and Conditions',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ============================================
          // SIGN UP BUTTON
          // ============================================
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: isLoading ? null : _handleSignup,

              child: isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : const Text('Sign Up'),
            ),
          ),

          const SizedBox(height: 24),

          // ============================================
          // DIVIDER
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
          // SOCIAL SIGN UP
          // ============================================
          SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton.icon(
              onPressed: isLoading
                  ? null
                  : () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Google Sign-Up coming soon!'),
                        ),
                      );
                    },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(
                Icons.g_mobiledata,
                color: AppColors.textPrimary,
              ),
              label: const Text(
                'Sign up with Google',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
