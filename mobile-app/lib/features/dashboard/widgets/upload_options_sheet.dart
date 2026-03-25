import 'dart:io';
import 'package:flutter/material.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';
import 'package:invoice_scanner/services/file_upload_service.dart';
// TODO: Uncomment when Firebase Storage service is available or replace with backend API
// import 'package:invoice_scanner/services/firebase_storage_service.dart';
import 'package:uuid/uuid.dart';

class UploadOptionsSheet extends StatefulWidget {
  const UploadOptionsSheet({super.key});

  // Static helper to show the modal
  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const UploadOptionsSheet(),
    );
  }

  @override
  State<UploadOptionsSheet> createState() => _UploadOptionsSheetState();
}

class _UploadOptionsSheetState extends State<UploadOptionsSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  final FileUploadService _uploadService = FileUploadService();
  // TODO: Replace with backend API when ready (Epic 4)
  // final FirebaseStorageService _firebaseStorage = FirebaseStorageService();
  final _uuid = const Uuid();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ============================================
  // FILE HANDLING METHODS
  // ============================================

  /// Handle camera scan
  Future<void> _handleCamera() async {
    final File? imageFile = await _uploadService.pickFromCamera(context);

    // Check if widget is still mounted after the await
    if (!mounted) return;

    if (imageFile != null) {
      await _handlePickedFile(imageFile, 'Camera');
    } else {
      Navigator.pop(context); // Close sheet if user cancelled the camera
    }
  }

  /// Handle gallery selection
  Future<void> _handleGallery() async {
    final File? imageFile = await _uploadService.pickFromGallery(context);

    if (!mounted) return;

    if (imageFile != null) {
      await _handlePickedFile(imageFile, 'Gallery');
    } else {
      Navigator.pop(context);
      Navigator.pop(context);
      Navigator.pop(context);
    }
  }

  /// Handle PDF file selection
  Future<void> _handleFiles() async {
    final File? pdfFile = await _uploadService.pickPDF(context);

    if (!mounted) return;

    if (pdfFile != null) {
      await _handlePickedFile(pdfFile, 'Files');
    } else {
      Navigator.pop(context);
    }
  }

  /// Process the picked file and upload to Firebase
  Future<void> _handlePickedFile(File file, String source) async {
    final fileSize = _uploadService.getFileSize(file);
    final fileExtension = _uploadService.getFileExtension(file);

    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    debugPrint('📄 FILE PICKED:');
    debugPrint('   Source: $source');
    debugPrint('   Path: ${file.path}');
    debugPrint('   Size: $fileSize');
    debugPrint('   Type: $fileExtension');
    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      // TODO: Get real user ID from AuthRepository when ready (Epic 4)
      // const String userId = 'user_123'; // ⭐ Replace with real user ID later
      final String invoiceId = _uuid.v4();

      // TODO: Replace with backend API upload when ready (Epic 4)
      // Upload to Firebase Storage
      // final String imageUrl = await _firebaseStorage.uploadInvoiceImage(
      //   userId: userId,
      //   invoiceId: invoiceId,
      //   file: file,
      // );

      debugPrint('✅ File ready for upload!');
      debugPrint('📄 Invoice ID: $invoiceId');
      // debugPrint('🔗 Image URL: $imageUrl');

      // Check mounted state before popping dialogs or showing snackbars
      if (!mounted) return;

      Navigator.pop(context); // Close the loading dialog
      Navigator.pop(context); // Close the bottom sheet

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('✅ Uploaded from $source'),
              const SizedBox(height: 4),
              Text(
                'Size: $fileSize | Type: $fileExtension',
                style: const TextStyle(fontSize: 12),
              ),
              Text(
                'Invoice ID: $invoiceId',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
          backgroundColor: AppColors.success,
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'VIEW',
            textColor: Colors.white,
            onPressed: () {
              debugPrint('View invoice: $invoiceId');
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      Navigator.pop(context); // Close the loading dialog

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Upload failed: $e'),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 4),
        ),
      );

      debugPrint('❌ Upload error: $e');
    }
  }

  // NOTE: _processInvoice has been removed as it was unused.

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      height: 250,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Add Invoice",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.grey),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 30),
          ScaleTransition(
            scale: _scaleAnimation,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildOption(
                  context,
                  icon: Icons.camera_alt_rounded,
                  color: AppColors.primary,
                  label: "Scan",
                  onTap: _handleCamera,
                ),
                _buildOption(
                  context,
                  icon: Icons.image_rounded,
                  color: Colors.purple,
                  label: "Gallery",
                  onTap: _handleGallery,
                ),
                _buildOption(
                  context,
                  icon: Icons.folder_rounded,
                  color: Colors.blue,
                  label: "Files",
                  onTap: _handleFiles,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOption(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 60,
            width: 60,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 30),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
