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
/// - First Name
/// - Last Name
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

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreeToTerms = false; // Terms and conditions checkbox

  /// Error message to display
  String? _errorMessage;

  /// Flag to track if we just attempted registration
  /// (prevents showing stale error states from other screens)
  bool _attemptedRegistration = false;

  // ============================================
  // CLEANUP
  // ============================================

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ============================================
  // VALIDATION
  // ============================================

  String? _validateFirstName(String? value) {
    if (value == null || value.isEmpty) {
      return 'First name is required';
    }
    if (value.length < 2) {
      return 'First name must be at least 2 characters';
    }
    return null;
  }

  String? _validateLastName(String? value) {
    if (value == null || value.isEmpty) {
      return 'Last name is required';
    }
    if (value.length < 2) {
      return 'Last name must be at least 2 characters';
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

    // Mark that we're attempting registration
    setState(() {
      _errorMessage = null;
      _attemptedRegistration = true;
    });

    // Get input values
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    // Create UserCreate object
    final userCreate = UserCreate(
      email: email,
      password: password,
      firstName: firstName,
      lastName: lastName,
    );

    // Call AuthController.register() via Riverpod
    // The response (error or success) will be handled in build() via authState listener
    await ref.read(authControllerProvider.notifier).register(userCreate);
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

    // Listen for auth state changes to handle navigation and errors
    ref.listen(authControllerProvider, (previous, next) {
      next.when(
        data: (user) {
          if (user != null) {
            setState(() {
              _errorMessage = null;
              _attemptedRegistration = false;
            });
            // Clear the entire navigation stack and navigate to dashboard
            // This ensures no back button appears and behaves like direct login
            Navigator.of(
              context,
            ).pushNamedAndRemoveUntil('/dashboard', (route) => false);
          }
        },
        error: (error, stackTrace) {
          final errorMsg = error.toString();
          String displayMessage = 'Registration failed. Please try again.';

          if (errorMsg.contains('already registered') ||
              errorMsg.contains('already in use')) {
            displayMessage = 'Email already in use';
          } else if (errorMsg.contains('Connection')) {
            displayMessage = 'Network error. Please check your internet.';
          } else if (errorMsg.contains('Validation')) {
            displayMessage = 'Please check your input and try again.';
          }

          setState(() => _errorMessage = displayMessage);

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(displayMessage),
              backgroundColor: AppColors.error,
              duration: const Duration(seconds: 3),
            ),
          );
        },
        loading: () {
          setState(() => _errorMessage = null);
        },
      );
    });

    // Check for existing error state if widget was recreated AND we tried to register
    if (authState.hasError && _errorMessage == null && _attemptedRegistration) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          authState.when(
            data: (_) {},
            error: (error, _) {
              final errorMsg = error.toString();
              String displayMessage = 'Registration failed. Please try again.';

              if (errorMsg.contains('already registered') ||
                  errorMsg.contains('already in use')) {
                displayMessage = 'Email already in use';
              } else if (errorMsg.contains('Connection')) {
                displayMessage = 'Network error. Please check your internet.';
              } else if (errorMsg.contains('Validation')) {
                displayMessage = 'Please check your input and try again.';
              }

              setState(() => _errorMessage = displayMessage);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(displayMessage),
                  backgroundColor: AppColors.error,
                  duration: const Duration(seconds: 3),
                ),
              );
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
          // FIRST NAME INPUT
          // ============================================
          TextFormField(
            controller: _firstNameController,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            enabled: !isLoading,
            textCapitalization: TextCapitalization.words,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),

            decoration: const InputDecoration(
              labelText: 'First Name',
              prefixIcon: Icon(Icons.person_outline),
            ),

            validator: _validateFirstName,
          ),

          const SizedBox(height: 16),

          // ============================================
          // LAST NAME INPUT
          // ============================================
          TextFormField(
            controller: _lastNameController,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            enabled: !isLoading,
            textCapitalization: TextCapitalization.words,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),

            decoration: const InputDecoration(
              labelText: 'Last Name',
              prefixIcon: Icon(Icons.person_outline),
            ),

            validator: _validateLastName,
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
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),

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
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),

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
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),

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
