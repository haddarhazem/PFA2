import 'dart:io';
import 'package:flutter/material.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';
import 'package:invoice_scanner/services/file_upload_service.dart';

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
      // TODO: Navigate to preview/processing screen
      _handlePickedFile(imageFile, 'Camera');
    }
  }

  /// Handle gallery selection
  Future<void> _handleGallery() async {
    Navigator.pop(context); // Close sheet first

    final File? imageFile = await _uploadService.pickFromGallery(context);

    if (imageFile != null) {
      // TODO: Navigate to preview/processing screen
      _handlePickedFile(imageFile, 'Gallery');
    }
  }

  /// Handle PDF file selection
  Future<void> _handleFiles() async {
    Navigator.pop(context); // Close sheet first

    final File? pdfFile = await _uploadService.pickPDF(context);

    if (pdfFile != null) {
      // TODO: Navigate to PDF preview/processing screen
      _handlePickedFile(pdfFile, 'Files');
    }
  }

  /// Process the picked file
  void _handlePickedFile(File file, String source) {
    // Get file info
    final fileSize = _uploadService.getFileSize(file);
    final fileExtension = _uploadService.getFileExtension(file);

    // Show confirmation (temporary - replace with navigation to preview screen)
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('File picked from $source'),
            Text(
              'Size: $fileSize | Type: $fileExtension',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        backgroundColor: AppColors.success,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'PROCESS',
          textColor: Colors.white,
          onPressed: () {
            // TODO: Navigate to invoice processing screen
            _processInvoice(file);
          },
        ),
      ),
    );

    // Log for debugging
    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    debugPrint('📄 FILE PICKED:');
    debugPrint('   Source: $source');
    debugPrint('   Path: ${file.path}');
    debugPrint('   Size: $fileSize');
    debugPrint('   Type: $fileExtension');
    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
  }

  /// Process the invoice (upload to backend, extract data, etc.)
  void _processInvoice(File file) {
    // TODO: Implement invoice processing logic:
    // 1. Upload file to backend
    // 2. Run OCR/text extraction
    // 3. Parse invoice data
    // 4. Navigate to review screen

    debugPrint('🔄 Processing invoice: ${file.path}');

    // Example: Navigate to processing screen (create this later)
    // Navigator.pushNamed(
    //   context,
    //   '/invoice-processing',
    //   arguments: {'file': file},
    // );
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
                  onTap: _handleCamera, // ✅ Real functionality
                ),
                _buildOption(
                  context,
                  icon: Icons.image_rounded,
                  color: Colors.purple,
                  label: "Gallery",
                  onTap: _handleGallery, // ✅ Real functionality
                ),
                _buildOption(
                  context,
                  icon: Icons.folder_rounded,
                  color: Colors.blue,
                  label: "Files",
                  onTap: _handleFiles, // ✅ Real functionality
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
