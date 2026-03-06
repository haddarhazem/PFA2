import 'dart:io';
import 'package:flutter/material.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';
import 'package:invoice_scanner/services/file_upload_service.dart';
import 'package:invoice_scanner/services/firebase_storage_service.dart'; // ⭐ NEW
import 'package:uuid/uuid.dart'; // ⭐ NEW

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
  final FirebaseStorageService _firebaseStorage =
      FirebaseStorageService(); // ⭐ NEW
  final _uuid = const Uuid(); // ⭐ NEW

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
    Navigator.pop(context); // Close sheet first

    final File? imageFile = await _uploadService.pickFromCamera(context);

    if (imageFile != null) {
      _handlePickedFile(imageFile, 'Camera');
    }
  }

  /// Handle gallery selection
  Future<void> _handleGallery() async {
    Navigator.pop(context); // Close sheet first

    final File? imageFile = await _uploadService.pickFromGallery(context);

    if (imageFile != null) {
      _handlePickedFile(imageFile, 'Gallery');
    }
  }

  /// Handle PDF file selection
  Future<void> _handleFiles() async {
    Navigator.pop(context); // Close sheet first

    final File? pdfFile = await _uploadService.pickPDF(context);

    if (pdfFile != null) {
      _handlePickedFile(pdfFile, 'Files');
    }
  }

  /// Process the picked file and upload to Firebase
  Future<void> _handlePickedFile(File file, String source) async {
    // Get file info
    final fileSize = _uploadService.getFileSize(file);
    final fileExtension = _uploadService.getFileExtension(file);

    // Log for debugging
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
      // TODO: Get actual user ID from your auth system
      const String userId = 'user_123'; // ⭐ Replace with real user ID later

      // Generate unique invoice ID
      final String invoiceId = _uuid.v4();

      // Upload to Firebase Storage
      final String imageUrl = await _firebaseStorage.uploadInvoiceImage(
        userId: userId,
        invoiceId: invoiceId,
        file: file,
      );

      debugPrint('✅ Firebase upload successful!');
      debugPrint('📄 Invoice ID: $invoiceId');
      debugPrint('🔗 Image URL: $imageUrl');

      // Close loading dialog
      if (context.mounted) Navigator.pop(context);

      // Show success message
      if (context.mounted) {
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
                // TODO: Navigate to invoice details
                debugPrint('View invoice: $invoiceId');
              },
            ),
          ),
        );
      }

      // TODO: Send metadata to FastAPI backend
      // await InvoiceApiService().createInvoice(
      //   userId: userId,
      //   invoiceId: invoiceId,
      //   imageUrl: imageUrl,
      // );
    } catch (e) {
      // Close loading dialog
      if (context.mounted) Navigator.pop(context);

      // Show error message
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed: $e'),
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 4),
          ),
        );
      }

      debugPrint('❌ Upload error: $e');
    }
  }

  /// Process the invoice (kept for future use)
  void _processInvoice(File file) {
    // This method is now integrated into _handlePickedFile
    // Keeping it here for backward compatibility
    debugPrint('🔄 Processing invoice: ${file.path}');
  }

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
          // --- Header ---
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

          // --- Horizontal Options with Animation ---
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
              color: color.withOpacity(0.1),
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
