import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:image/image.dart' as img;
import 'package:invoice_scanner/core/theme/app_colors.dart';
import 'package:invoice_scanner/core/theme/app_theme.dart';
import 'package:invoice_scanner/core/widgets/formatters.dart';
import 'package:invoice_scanner/core/widgets/invoice_status.dart';
import 'package:invoice_scanner/core/widgets/stud_row.dart';
import 'package:invoice_scanner/controllers/auth_controller.dart';
import 'package:invoice_scanner/controllers/user_profile_controller.dart';
import 'package:invoice_scanner/controllers/profile_controller.dart';
import 'package:invoice_scanner/models/auth_models.dart';
import 'dart:async';

// Firebase Storage bucket name (from your Firebase project)
const String firebaseBucketName = 'invoice-scanner-664cc';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  int _avatarCacheBuster = 0; // Cache buster for avatar refresh
  bool _isUploadingAvatar = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reset cache buster every time this screen is viewed
    // This ensures we always fetch fresh avatar on screen load
    setState(() {
      _avatarCacheBuster = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final statsAsync = ref.watch(profileStatsProvider);

    return authState.when(
      data: (user) {
        if (user == null) {
          return const Center(child: Text('User not found'));
        }

        final p = AppPalette.of(context);

        return RefreshIndicator(
          onRefresh: () async {
            // ignore: unused_result
            ref.refresh(profileStatsProvider);
          },
          child: ListView(
            padding: EdgeInsets.only(
              bottom: 32 + MediaQuery.of(context).padding.bottom,
            ),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _buildProfileHeader(user),
              _buildSectionLabel(context, 'Your invoices'),
              _buildStatsSection(statsAsync),
              _buildSectionLabel(context, 'Account'),
              _Group(
                children: [
                  _SettingsRow(
                    icon: Icons.badge_outlined,
                    title: 'Edit name',
                    onTap: () => _showEditProfileDialog(user),
                  ),
                  _SettingsRow(
                    icon: Icons.lock_outline,
                    title: 'Change password',
                    onTap: _showPasswordChangeDialog,
                  ),
                  _SettingsRow(
                    icon: Icons.logout,
                    title: 'Log out',
                    onTap: () => _confirmLogout(ref, context),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _Group(
                children: [
                  _SettingsRow(
                    icon: Icons.delete_outline,
                    title: 'Delete account',
                    subtitle: 'Removes your invoices and data for good',
                    color: p.attention,
                    onTap: () => _showDeleteAccountDialog(ref, context),
                  ),
                ],
              ),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) {
        debugPrint('Profile load failed: $error');
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              "Couldn't load your profile. Check your connection and try again.",
              textAlign: TextAlign.center,
            ),
          ),
        );
      },
    );
  }

  Widget _buildProfileHeader(UserResponse user) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final top = MediaQuery.of(context).padding.top;
    final initials = [
      user.firstName,
      user.lastName,
    ].where((s) => s.isNotEmpty).map((s) => s[0].toUpperCase()).join();
    final role = user.role;

    return Container(
      color: p.cobalt,
      padding: EdgeInsets.fromLTRB(20, top + 20, 20, 28),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Change profile photo',
            child: GestureDetector(
              onTap: () {
                if (!_isUploadingAvatar) _showAvatarPickerMenu(context);
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    key: ValueKey(_getFirebaseAvatarUrl(user.id)),
                    radius: 34,
                    backgroundColor: p.onCobalt.withValues(alpha: 0.16),
                    foregroundImage: _isUploadingAvatar
                        ? null
                        : NetworkImage(_getFirebaseAvatarUrl(user.id)),
                    onForegroundImageError: _isUploadingAvatar
                        ? null
                        : (e, s) {},
                    child: _isUploadingAvatar
                        ? SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.onCobalt,
                            ),
                          )
                        : Text(
                            initials.isEmpty ? '?' : initials,
                            style: text.titleLarge?.copyWith(color: p.onCobalt),
                          ),
                  ),
                  if (!_isUploadingAvatar)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: p.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.cobalt, width: 2),
                        ),
                        child: Icon(
                          Icons.photo_camera_outlined,
                          size: 14,
                          color: p.cobaltText,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${user.firstName} ${user.lastName}'.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge?.copyWith(color: p.onCobalt),
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(color: p.onCobaltMuted),
                ),
                if (role != null &&
                    role.isNotEmpty &&
                    role.toLowerCase() != 'user') ...[
                  const SizedBox(height: 2),
                  Text(
                    role[0].toUpperCase() + role.substring(1).toLowerCase(),
                    style: text.bodySmall?.copyWith(color: p.onCobaltMuted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showEditProfileDialog(UserResponse user) {
    final firstCtrl = TextEditingController(text: user.firstName);
    final lastCtrl = TextEditingController(text: user.lastName);
    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Edit name'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: firstCtrl,
                decoration: InputDecoration(
                  labelText: 'First name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: lastCtrl,
                decoration: InputDecoration(
                  labelText: 'Last name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: TextStyle(color: AppPalette.of(context).inkMuted),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      setState(() => isSaving = true);
                      try {
                        await ref
                            .read(authControllerProvider.notifier)
                            .updateProfile(
                              firstName: firstCtrl.text,
                              lastName: lastCtrl.text,
                            );
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Profile updated successfully'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setState(() => isSaving = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                "Couldn't save your name. Check your connection and try again.",
                              ),
                            ),
                          );
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 10),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: AppPalette.of(context).inkMuted,
        ),
      ),
    );
  }

  Future<void> _confirmLogout(WidgetRef ref, BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'You will need your email and password to sign back in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay signed in'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      ref.read(authControllerProvider.notifier).logout();
    }
  }

  void _showPasswordChangeDialog() {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool currentPassObscure = true;
    bool newPassObscure = true;
    bool confirmPassObscure = true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Change password',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "Enter your current password, then the new one twice.",
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppPalette.of(context).inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),

                // --- CONTENT ---
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Current Password
                      TextField(
                        controller: currentPasswordController,
                        obscureText: currentPassObscure,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          labelText: 'Current password',
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w500,
                          ),
                          prefixIcon: Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              currentPassObscure
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () => setState(
                              () => currentPassObscure = !currentPassObscure,
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: AppPalette.of(context).hairline,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // New Password
                      TextField(
                        controller: newPasswordController,
                        obscureText: newPassObscure,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          labelText: 'New password',
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w500,
                          ),
                          prefixIcon: Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              newPassObscure
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () => setState(
                              () => newPassObscure = !newPassObscure,
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: AppPalette.of(context).hairline,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                          helperText:
                              '8-128 chars, 1 uppercase, 1 lowercase, 1 digit, 1 special char',
                          helperStyle: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Confirm Password
                      TextField(
                        controller: confirmPasswordController,
                        obscureText: confirmPassObscure,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          labelText: 'Confirm new password',
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w500,
                          ),
                          prefixIcon: Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              confirmPassObscure
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () => setState(
                              () => confirmPassObscure = !confirmPassObscure,
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: AppPalette.of(context).hairline,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Consumer(
                              builder: (context, ref, _) {
                                final profileState = ref.watch(
                                  userProfileControllerProvider,
                                );
                                return ElevatedButton(
                                  onPressed: profileState.isUpdating
                                      ? null
                                      : () async {
                                          if (newPasswordController.text !=
                                              confirmPasswordController.text) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Passwords do not match',
                                                ),
                                              ),
                                            );
                                            return;
                                          }

                                          await ref
                                              .read(
                                                userProfileControllerProvider
                                                    .notifier,
                                              )
                                              .changePassword(
                                                currentPasswordController.text,
                                                newPasswordController.text,
                                              );

                                          if (!context.mounted) return;
                                          Navigator.pop(context);

                                          final message = ref
                                              .read(
                                                userProfileControllerProvider,
                                              )
                                              .updateMessage;

                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                message ??
                                                    'Password changed successfully',
                                              ),
                                              backgroundColor:
                                                  message?.contains(
                                                        'success',
                                                      ) ??
                                                      false
                                                  ? AppPalette.of(
                                                      context,
                                                    ).verified
                                                  : AppPalette.of(
                                                      context,
                                                    ).attention,
                                            ),
                                          );
                                        },
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: profileState.isUpdating
                                      ? const SizedBox(
                                          height: 18,
                                          width: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  Colors.white,
                                                ),
                                          ),
                                        )
                                      : const Text(
                                          'Update password',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDeleteAccountDialog(WidgetRef ref, BuildContext context) {
    final passwordController = TextEditingController();
    bool isObscure = true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Delete your account?',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppPalette.of(context).attention,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "This can't be undone. Your invoices and profile are removed for good.",
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppPalette.of(context).inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),

                // --- CONTENT ---
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppPalette.of(
                            context,
                          ).attention.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppPalette.of(
                              context,
                            ).attention.withValues(alpha: 0.2),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: AppPalette.of(context).attention,
                              size: 20,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Enter your password to confirm deletion',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Password Input
                      TextField(
                        controller: passwordController,
                        obscureText: isObscure,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          labelText: 'Your password',
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w500,
                          ),
                          prefixIcon: Icon(
                            Icons.lock_outline,
                            color: AppPalette.of(context).attention,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              isObscure
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: AppPalette.of(context).attention,
                            ),
                            onPressed: () =>
                                setState(() => isObscure = !isObscure),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: AppPalette.of(context).hairline,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Consumer(
                              builder: (context, ref, _) {
                                final profileState = ref.watch(
                                  userProfileControllerProvider,
                                );
                                return ElevatedButton(
                                  onPressed: profileState.isUpdating
                                      ? null
                                      : () async {
                                          if (passwordController.text.isEmpty) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Please enter your password',
                                                ),
                                              ),
                                            );
                                            return;
                                          }

                                          // Show confirmation popup
                                          final confirmed = await showDialog<bool>(
                                            context: context,
                                            barrierDismissible: false,
                                            builder: (ctx) => Dialog(
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    decoration: BoxDecoration(
                                                      color:
                                                          AppPalette.of(context)
                                                              .attention
                                                              .withValues(
                                                                alpha: 0.1,
                                                              ),
                                                      borderRadius:
                                                          const BorderRadius.only(
                                                            topLeft:
                                                                Radius.circular(
                                                                  16,
                                                                ),
                                                            topRight:
                                                                Radius.circular(
                                                                  16,
                                                                ),
                                                          ),
                                                    ),
                                                    padding:
                                                        const EdgeInsets.all(
                                                          20,
                                                        ),
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          Icons.help_outline,
                                                          color: AppPalette.of(
                                                            context,
                                                          ).attention,
                                                          size: 28,
                                                        ),
                                                        const SizedBox(
                                                          width: 12,
                                                        ),
                                                        const Expanded(
                                                          child: Text(
                                                            'Delete account',
                                                            style: TextStyle(
                                                              color: AppColors
                                                                  .error,
                                                              fontSize: 18,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.all(
                                                          20,
                                                        ),
                                                    child: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        const Text(
                                                          'This will permanently delete your account and all associated data. This action cannot be undone.',
                                                          style: TextStyle(
                                                            color: AppColors
                                                                .textPrimary,
                                                            fontSize: 14,
                                                            height: 1.5,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                          ),
                                                          textAlign:
                                                              TextAlign.center,
                                                        ),
                                                        const SizedBox(
                                                          height: 20,
                                                        ),
                                                        Row(
                                                          children: [
                                                            Expanded(
                                                              child: OutlinedButton(
                                                                onPressed: () =>
                                                                    Navigator.pop(
                                                                      ctx,
                                                                      false,
                                                                    ),
                                                                style: OutlinedButton.styleFrom(
                                                                  padding:
                                                                      const EdgeInsets.symmetric(
                                                                        vertical:
                                                                            12,
                                                                      ),
                                                                  shape: RoundedRectangleBorder(
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                          10,
                                                                        ),
                                                                  ),
                                                                ),
                                                                child: const Text(
                                                                  'Cancel',
                                                                  style: TextStyle(
                                                                    color: AppColors
                                                                        .textSecondary,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              width: 12,
                                                            ),
                                                            Expanded(
                                                              child: ElevatedButton(
                                                                onPressed: () =>
                                                                    Navigator.pop(
                                                                      ctx,
                                                                      true,
                                                                    ),
                                                                style: ElevatedButton.styleFrom(
                                                                  backgroundColor:
                                                                      AppColors
                                                                          .error,
                                                                  foregroundColor:
                                                                      Colors
                                                                          .white,
                                                                  padding:
                                                                      const EdgeInsets.symmetric(
                                                                        vertical:
                                                                            12,
                                                                      ),
                                                                  shape: RoundedRectangleBorder(
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                          10,
                                                                        ),
                                                                  ),
                                                                ),
                                                                child: const Text(
                                                                  'Yes, Delete',
                                                                  style: TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold,
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          );

                                          if (confirmed != true) return;

                                          // User confirmed, proceed with deletion
                                          await ref
                                              .read(
                                                userProfileControllerProvider
                                                    .notifier,
                                              )
                                              .deleteAccount(
                                                passwordController.text,
                                              );

                                          if (!context.mounted) return;
                                          Navigator.pop(context);

                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Account deleted successfully',
                                              ),
                                            ),
                                          );
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppPalette.of(
                                      context,
                                    ).attention,
                                    foregroundColor: Theme.of(
                                      context,
                                    ).colorScheme.onError,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: profileState.isUpdating
                                      ? const SizedBox(
                                          height: 18,
                                          width: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  Colors.white,
                                                ),
                                          ),
                                        )
                                      : const Text(
                                          'Continue',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAvatarPickerMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text(
                'Take a photo',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              onTap: () async {
                Navigator.pop(context);
                await _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.image),
              title: const Text(
                'Choose from gallery',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              onTap: () async {
                Navigator.pop(context);
                await _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text(
                'Cancel',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final image = await ImagePicker().pickImage(source: source);
      if (image == null) return;

      if (!context.mounted) return;

      // Read image file
      final imageFile = File(image.path);
      final imageBytes = await imageFile.readAsBytes();

      setState(() => _isUploadingAvatar = true);

      // Decode and compress image
      final decodedImage = img.decodeImage(imageBytes);
      if (decodedImage == null) {
        throw Exception('Failed to decode image');
      }

      // Compress image (resize to max 500x500 and reduce quality)
      final resized = img.copyResize(decodedImage, width: 500, height: 500);

      // Encode to JPEG with 80% quality
      final compressedBytes = img.encodeJpg(resized, quality: 80);

      // Save compressed image to temporary file for upload
      final tempDir = Directory.systemTemp;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final compressedFile = File(
        '${tempDir.path}/avatar_compressed_$timestamp.jpg',
      );
      await compressedFile.writeAsBytes(compressedBytes);

      // INSTANT UPLOAD
      await ref
          .read(authControllerProvider.notifier)
          .uploadAvatar(compressedFile.path);
      imageCache.clear();

      if (!context.mounted) return;

      setState(() {
        _avatarCacheBuster++;
        _isUploadingAvatar = false;
      });

      unawaited(ref.refresh(authControllerProvider.future));

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Avatar updated successfully')),
      );
    } catch (e) {
      if (!context.mounted) return;
      setState(() => _isUploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Couldn't update your photo. Try another image."),
        ),
      );
    }
  }

  /// Constructs the Firebase Storage public URL for a user's avatar
  /// Uses the new Firebase Storage URL format that works with uniform bucket-level access
  /// Format: https://storage.googleapis.com/{bucket}.firebasestorage.app/avatars/{user_id}.jpg
  /// Includes cache buster parameter to force image refresh after upload
  String _getFirebaseAvatarUrl(String userId) {
    return 'https://storage.googleapis.com/$firebaseBucketName.firebasestorage.app/avatars/$userId.jpg?v=$_avatarCacheBuster';
  }

  Widget _buildStatsSection(AsyncValue<Map<String, dynamic>> statsAsync) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    const tabular = [FontFeature.tabularFigures()];

    return statsAsync.when(
      data: (stats) {
        final breakdown =
            stats['status_breakdown'] as Map<String, dynamic>? ?? {};
        int count(String key) => (breakdown[key] as num?)?.toInt() ?? 0;

        // Same vocabulary as the invoice list.
        final stages = <(InvoiceStage, int)>[
          (InvoiceStage.toReview, count('completed')),
          (InvoiceStage.reading, count('processing')),
          (InvoiceStage.queued, count('pending')),
          (InvoiceStage.verified, count('verified') + count('corrected')),
          (InvoiceStage.failed, count('failed')),
          (InvoiceStage.rejected, count('rejected')),
        ].where((s) => s.$2 > 0).toList();

        return _Group(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Figure(
                      label: 'Invoices',
                      value: '${(stats['total_invoices'] as num?) ?? 0}',
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: _Figure(
                      label: 'Total spend · all time',
                      value: formatAmount(stats['total_expenses']),
                      unit: 'TND',
                    ),
                  ),
                ],
              ),
            ),
            for (final (stage, n) in stages)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    SizedBox(width: 44, child: StudRow(stage: stage)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        stage.label,
                        style: text.bodyLarge?.copyWith(
                          color:
                              stage.needsAttention ||
                                  stage == InvoiceStage.verified
                              ? stage.color(p)
                              : p.ink,
                        ),
                      ),
                    ),
                    Text(
                      '$n',
                      style: text.titleMedium?.copyWith(fontFeatures: tabular),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.all(32.0),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => _Group(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              "Couldn't load your totals. Pull down to try again.",
              style: text.bodyMedium?.copyWith(color: p.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

/// A flat surface with hairline dividers between its rows.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.color,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final tint = color;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: tint ?? p.inkMuted),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.bodyLarge?.copyWith(
                      color: tint ?? p.ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(subtitle!, style: text.bodySmall),
                ],
              ),
            ),
            if (tint == null)
              Icon(Icons.chevron_right, size: 20, color: p.inkMuted),
          ],
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, this.unit});

  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            text: value,
            children: [
              if (unit != null)
                TextSpan(
                  text: ' $unit',
                  style: text.bodyMedium?.copyWith(color: p.inkMuted),
                ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.headlineSmall?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
