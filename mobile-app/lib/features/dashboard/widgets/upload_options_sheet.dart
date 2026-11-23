import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';
import 'package:invoice_scanner/controllers/invoice_list_controller.dart';
import 'package:invoice_scanner/core/providers/app_providers.dart';

class UploadOptionsSheet extends ConsumerStatefulWidget {
  const UploadOptionsSheet({super.key});

  // Static helper to show the modal
  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (_) => const UploadOptionsSheet(),
    );
  }

  @override
  ConsumerState<UploadOptionsSheet> createState() => _UploadOptionsSheetState();
}

class _UploadOptionsSheetState extends ConsumerState<UploadOptionsSheet> {
  // ============================================
  // FILE HANDLING METHODS
  // ============================================

  /// Handle camera scan
  Future<void> _handleCamera() async {
    try {
      final uploadService = ref.read(fileUploadServiceProvider);
      debugPrint('📸 Starting camera capture...');
      final File? imageFile = await uploadService.pickFromCamera(context);

      if (!mounted) return;

      if (imageFile != null) {
        debugPrint('✅ Camera photo captured: ${imageFile.path}');

        // Show crop screen
        debugPrint('🔪 Starting crop...');
        final File? croppedFile = await uploadService.cropImage(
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
      final uploadService = ref.read(fileUploadServiceProvider);
      debugPrint('🖼️  Starting gallery pick...');
      final File? imageFile = await uploadService.pickFromGallery(context);

      if (!mounted) return;

      if (imageFile != null) {
        debugPrint('✅ Gallery image selected: ${imageFile.path}');

        // Show crop screen
        debugPrint('🔪 Starting crop...');
        final File? croppedFile = await uploadService.cropImage(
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
    if (kIsWeb) return _handleWebFile();
    final uploadService = ref.read(fileUploadServiceProvider);
    final File? pdfFile = await uploadService.pickPDF(context);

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

  /// Web has no file system: pick the file with its bytes and upload those.
  Future<void> _handleWebFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
      withData: true,
    );
    if (!mounted) return;
    final picked = result?.files.single;
    final bytes = picked?.bytes;
    if (picked == null || bytes == null) {
      if (Navigator.canPop(context)) Navigator.pop(context);
      return;
    }
    if (bytes.length > 10 * 1024 * 1024) {
      _showErrorSnackBar('File is too large. Maximum size is 10MB.');
      return;
    }
    await _upload(picked.name, bytes: bytes);
  }

  /// Process the picked file and upload to Firebase
  Future<void> _handlePickedFile(File file, String source) async {
    final uploadService = ref.read(fileUploadServiceProvider);
    final fileSize = uploadService.getFileSize(file);
    final fileExtension = uploadService.getFileExtension(file);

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

    await _upload(file.path);
  }

  /// Uploads a file (by path on Android, by bytes on web) with a progress
  /// dialog, then refreshes the list.
  Future<void> _upload(String path, {List<int>? bytes}) async {
    // Create a reactive notifier for the upload progress
    final ValueNotifier<int> uploadProgress = ValueNotifier<int>(0);

    // Show reactive loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: ValueListenableBuilder<int>(
            valueListenable: uploadProgress,
            builder: (context, progress, child) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Uploading invoice',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(value: progress / 100.0),
                  const SizedBox(height: 8),
                  Text(
                    '$progress%',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    try {
      final invoiceRepository = ref.read(invoiceRepositoryProvider);
      // Upload to backend
      final response = await invoiceRepository.uploadInvoice(
        path,
        (progress) => uploadProgress.value = progress,
        bytes: bytes,
      );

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
        const SnackBar(content: Text('Invoice uploaded. Reading it now.')),
      );
    } catch (e) {
      if (!mounted) return;

      Navigator.pop(context); // Close the loading dialog
      _showErrorSnackBar(
        "Couldn't upload the invoice. Check your connection and try again.",
      );
      debugPrint('❌ Upload error: $e');
    }
  }

  /// Helper to show error snackbars
  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Add an invoice', style: text.titleLarge),
            ),
            _buildOption(
              context,
              icon: Icons.document_scanner_outlined,
              label: 'Scan with the camera',
              hint: 'Best for paper invoices',
              onTap: _handleCamera,
            ),
            _buildOption(
              context,
              icon: Icons.photo_library_outlined,
              label: 'Choose a photo',
              hint: 'From your gallery',
              onTap: _handleGallery,
            ),
            _buildOption(
              context,
              icon: Icons.picture_as_pdf_outlined,
              label: 'Import a file',
              hint: 'PDF or image from your files',
              onTap: _handleFiles,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOption(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String hint,
    required VoidCallback onTap,
  }) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: p.surfaceSunk,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: p.cobaltText, size: 22),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: text.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(hint, style: text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
