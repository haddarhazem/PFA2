import 'package:flutter/material.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';

/// **FORGOT PASSWORD FORM WIDGET**
/// Handles password reset request
///
/// FLOW:
/// 1. User enters email
/// 2. Validates email format
/// 3. Sends reset link to email
/// 4. Shows success confirmation
class ForgotPasswordForm extends StatefulWidget {
  const ForgotPasswordForm({super.key});

  @override
  State<ForgotPasswordForm> createState() => _ForgotPasswordFormState();
}

class _ForgotPasswordFormState extends State<ForgotPasswordForm> {
  // ============================================
  // STATE VARIABLES
  // ============================================

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  bool _isLoading = false;
  bool _emailSent = false; // Track if reset email was sent

  // ============================================
  // CLEANUP
  // ============================================

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  // ============================================
  // VALIDATION
  // ============================================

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

  // ============================================
  // RESET PASSWORD ACTION
  // ============================================

  Future<void> _handleResetPassword() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isLoading = true);

    try {
      // final email = _emailController.text.trim();

      // TODO: Replace with your actual API call
      // await authService.sendPasswordResetEmail(email);

      // Simulating API call
      await Future.delayed(const Duration(seconds: 2));

      // Show success state
      if (mounted) {
        setState(() {
          _emailSent = true;
          _isLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isLoading = false);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send reset email: $error'),
            backgroundColor: AppColors.error,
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
    // If email was sent successfully, show confirmation
    if (_emailSent) {
      return _buildSuccessState();
    }

    // Otherwise show the form
    return _buildForm();
  }

  // ============================================
  // FORM STATE
  // ============================================

  Widget _buildForm() {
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
            textInputAction: TextInputAction.done,
            enabled: !_isLoading,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),

            onFieldSubmitted: (_) => _handleResetPassword(),

            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'Enter your email address',
              prefixIcon: Icon(Icons.email_outlined),
            ),

            validator: _validateEmail,
          ),

          const SizedBox(height: 32),

          // ============================================
          // RESET PASSWORD BUTTON
          // ============================================
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _handleResetPassword,

              child: _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : const Text('Send Reset Link'),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================
  // SUCCESS STATE (After email sent)
  // ============================================

  Widget _buildSuccessState() {
    return Column(
      children: [
        // Success Icon
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: .1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.mark_email_read_outlined,
            color: AppColors.success,
            size: 50,
          ),
        ),

        const SizedBox(height: 24),

        // Success Title
        const Text(
          'Check Your Email',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 12),

        // Success Message
        Text(
          'We sent a password reset link to\n${_emailController.text}',
          style: const TextStyle(
            fontSize: 16,
            color: AppColors.textSecondary,
            height: 1.5,
          ),
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 32),

        // Resend Button
        TextButton.icon(
          onPressed: () {
            setState(() {
              _emailSent = false;
              _isLoading = false;
            });
          },
          icon: const Icon(Icons.refresh, color: AppColors.primary),
          label: const Text(
            'Didn\'t receive the email? Resend',
            style: TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Back to Login Button
        SizedBox(
          width: double.infinity,
          height: 56,
          child: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Back to Sign In',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
