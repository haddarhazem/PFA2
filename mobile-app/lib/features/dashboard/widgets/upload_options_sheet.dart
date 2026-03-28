import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';
import 'package:invoice_scanner/services/file_upload_service.dart';
import 'package:invoice_scanner/repositories/invoice_repository.dart';
import 'package:invoice_scanner/core/network/api_client.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';
import 'package:invoice_scanner/controllers/invoice_list_controller.dart';

class UploadOptionsSheet extends ConsumerStatefulWidget {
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
  ConsumerState<UploadOptionsSheet> createState() => _UploadOptionsSheetState();
}

class _UploadOptionsSheetState extends ConsumerState<UploadOptionsSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  final FileUploadService _uploadService = FileUploadService();
  late final InvoiceRepository _invoiceRepository = InvoiceRepository(
    ApiClient(TokenStorageService()),
  );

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
    try {
      debugPrint('📸 Starting camera capture...');
      final File? imageFile = await _uploadService.pickFromCamera(context);

      if (!mounted) return;

      if (imageFile != null) {
        debugPrint('✅ Camera photo captured: ${imageFile.path}');

        // Show crop screen
        debugPrint('🔪 Starting crop...');
        final File? croppedFile = await _uploadService.cropImage(
          imageFile,
          context: context,
          canGoBack: true,
        );

        if (!mounted) return;

        if (croppedFile != null) {
          debugPrint('✅ Crop successful, uploading...');
          await _handlePickedFile(croppedFile, 'Camera');
        } else {
          debugPrint('❌ Crop cancelled by user');
          if (mounted && Navigator.canPop(context)) {
            Navigator.pop(context);
          }
        }
      } else {
        debugPrint('❌ Camera cancelled by user');
        if (mounted && Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      }
    } catch (e) {
      debugPrint('❌ Camera error: $e');
      if (mounted) {
        _showErrorSnackBar('Camera error: $e');
      }
    }
  }

  /// Handle gallery selection
  Future<void> _handleGallery() async {
    try {
      debugPrint('🖼️  Starting gallery pick...');
      final File? imageFile = await _uploadService.pickFromGallery(context);

      if (!mounted) return;

      if (imageFile != null) {
        debugPrint('✅ Gallery image selected: ${imageFile.path}');

        // Show crop screen
        debugPrint('🔪 Starting crop...');
        final File? croppedFile = await _uploadService.cropImage(
          imageFile,
          context: context,
          canGoBack: true,
        );

        if (!mounted) return;

        if (croppedFile != null) {
          debugPrint('✅ Crop successful, uploading...');
          await _handlePickedFile(croppedFile, 'Gallery');
        } else {
          debugPrint('❌ Crop cancelled by user');
          if (mounted && Navigator.canPop(context)) {
            Navigator.pop(context);
          }
        }
      } else {
        debugPrint('❌ Gallery cancelled by user');
        if (mounted && Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      }
    } catch (e) {
      debugPrint('❌ Gallery error: $e');
      if (mounted) {
        _showErrorSnackBar('Gallery error: $e');
      }
    }
  }

  /// Handle PDF file selection
  Future<void> _handleFiles() async {
    final File? pdfFile = await _uploadService.pickPDF(context);

    if (!mounted) return;

    if (pdfFile != null) {
      await _handlePickedFile(pdfFile, 'PDF');
    } else {
      // User cancelled file selection
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    }
  }

  /// Process the picked file and upload to Firebase
  Future<void> _handlePickedFile(File file, String source) async {
    final fileSize = _uploadService.getFileSize(file);
    final fileExtension = _uploadService.getFileExtension(file);

    // ============================================
    // LOCAL VALIDATION (Size & Type)
    // ============================================
    final int sizeInBytes = file.lengthSync();
    const int maxSize = 10 * 1024 * 1024; // 10MB

    if (sizeInBytes > maxSize) {
      _showErrorSnackBar('File is too large. Maximum size is 10MB.');
      return; // Stop execution
    }

    // Check file extension safely
    final String ext = file.path.split('.').last.toLowerCase();
    const allowedExtensions = ['jpg', 'jpeg', 'png', 'pdf'];

    if (!allowedExtensions.contains(ext)) {
      _showErrorSnackBar('Unsupported file type. Allowed: JPG, PNG, PDF.');
      return; // Stop execution
    }

    // ============================================
    // PROCEED TO UPLOAD
    // ============================================

    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    debugPrint('📄 FILE PICKED:');
    debugPrint('   Source: $source');
    debugPrint('   Path: ${file.path}');
    debugPrint('   Size: $fileSize');
    debugPrint('   Type: $fileExtension');
    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

    // Create a reactive notifier for the upload progress
    final ValueNotifier<int> uploadProgress = ValueNotifier<int>(0);

    // Show reactive loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: ValueListenableBuilder<int>(
            valueListenable: uploadProgress,
            builder: (context, progress, child) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Uploading Invoice...',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(
                    value: progress / 100.0,
                    backgroundColor: Colors.grey[200],
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$progress%',
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    try {
      // Upload to backend
      final response = await _invoiceRepository.uploadInvoice(file.path, (
        progress,
      ) {
        uploadProgress.value = progress; // Update the UI in real-time
      });

      debugPrint('✅ Backend upload successful!');
      debugPrint('📄 Invoice ID: ${response.invoiceId}');
      debugPrint('💬 Message: ${response.message}');

      // Refresh the dashboard list to show the newly uploaded invoice!
      ref.read(invoiceListControllerProvider.notifier).refresh();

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
                'Invoice ID: ${response.invoiceId}',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
          backgroundColor: AppColors.success,
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'CLOSE',
            textColor: Colors.white,
            onPressed: () {
              // Close snackbar
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      Navigator.pop(context); // Close the loading dialog
      _showErrorSnackBar('Upload failed: ${e.toString()}');
      debugPrint('❌ Upload error: $e');
    }
  }

  /// Helper to show error snackbars
  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.error,
        duration: const Duration(seconds: 4),
      ),
    );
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
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
