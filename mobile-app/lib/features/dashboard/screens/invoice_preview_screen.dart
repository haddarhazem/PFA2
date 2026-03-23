import 'dart:io';
import 'package:flutter/material.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';

/// **INVOICE PREVIEW SCREEN**
/// Shows the picked image/PDF before processing
/// Allows user to:
/// - Review the file
/// - Rotate image (if needed)
/// - Confirm or cancel upload
class InvoicePreviewScreen extends StatefulWidget {
  final File file;
  final String fileType; // 'image' or 'pdf'

  const InvoicePreviewScreen({
    super.key,
    required this.file,
    required this.fileType,
  });

  @override
  State<InvoicePreviewScreen> createState() => _InvoicePreviewScreenState();
}

class _InvoicePreviewScreenState extends State<InvoicePreviewScreen> {
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Review Invoice'),
        actions: [
          // Rotate button (only for images)
          if (widget.fileType == 'image')
            IconButton(
              icon: const Icon(Icons.rotate_right),
              onPressed: () {
                // TODO: Implement image rotation
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Rotation coming soon!')),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          // ============================================
          // FILE PREVIEW
          // ============================================
          Expanded(
            child: Center(
              child: widget.fileType == 'image'
                  ? _buildImagePreview()
                  : _buildPDFPreview(),
            ),
          ),

          // ============================================
          // ACTION BUTTONS
          // ============================================
          Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  // Cancel Button
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isProcessing
                          ? null
                          : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: const BorderSide(color: AppColors.error),
                        foregroundColor: AppColors.error,
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),

                  const SizedBox(width: 16),

                  // Process Button
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _isProcessing ? null : _handleProcessInvoice,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _isProcessing
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Process Invoice'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================
  // IMAGE PREVIEW
  // ============================================

  Widget _buildImagePreview() {
    return InteractiveViewer(
      minScale: 0.5,
      maxScale: 4.0,
      child: Image.file(widget.file, fit: BoxFit.contain),
    );
  }

  // ============================================
  // PDF PREVIEW
  // ============================================

  Widget _buildPDFPreview() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: AppColors.error.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(
            Icons.picture_as_pdf,
            size: 50,
            color: AppColors.error,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          widget.file.path.split('/').last,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'PDF Preview',
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
      ],
    );
  }

  // ============================================
  // PROCESS INVOICE
  // ============================================

  Future<void> _handleProcessInvoice() async {
    setState(() => _isProcessing = true);

    try {
      // TODO: Implement your processing logic:
      // 1. Upload file to backend
      // 2. Run OCR/text extraction
      // 3. Parse invoice data
      // 4. Navigate to invoice details screen

      // Simulating processing
      await Future.delayed(const Duration(seconds: 2));

      if (mounted) {
        // Navigate back to dashboard or invoice details
        Navigator.pop(context);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invoice processed successfully!'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Processing failed: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }
}
