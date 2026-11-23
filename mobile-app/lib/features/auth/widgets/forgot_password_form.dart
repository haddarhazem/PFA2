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
          SnackBar(content: Text('Failed to send reset email: $error')),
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
                  : const Text('Send reset link'),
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
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.mark_email_read_outlined, color: p.verified, size: 28),
            const SizedBox(width: 12),
            Text('Check your email', style: text.titleLarge),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'We sent a reset link to ${_emailController.text}. It can take a minute to arrive.',
          style: text.bodyLarge?.copyWith(color: p.inkMuted),
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Back to sign in'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () {
            setState(() {
              _emailSent = false;
              _isLoading = false;
            });
          },
          child: const Text('Send the link again'),
        ),
      ],
    );
  }
}
