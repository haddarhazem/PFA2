import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/models/invoice_models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../controllers/invoice_detail_provider.dart';
import '../widgets/ocr_data_widget.dart';
import '../widgets/document_viewer_widget.dart';

class InvoiceDetailsScreen extends ConsumerWidget {
  final InvoiceResponse invoice;

  const InvoiceDetailsScreen({super.key, required this.invoice});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoiceDetailAsync = ref.watch(
      invoiceDetailProvider(invoice.invoiceId),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          "Invoice Details",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.grey.shade200, height: 1.0),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderCard(),
            const SizedBox(height: 24),

            const Text(
              "Extracted Data",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            // Render OCR Data dynamically using Riverpod
            invoiceDetailAsync.when(
              data: (detailedInvoice) {
                if (detailedInvoice.ocrResult == null) {
                  return const Text("No OCR data available yet.");
                }
                return OcrDataWidget(ocrResult: detailedInvoice.ocrResult!);
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Text(
                'Failed to load details: $err',
                style: const TextStyle(color: Colors.red),
              ),
            ),

            const SizedBox(height: 24),
            const Text(
              "Document Preview",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            // Render Document Viewer dynamically
            invoiceDetailAsync.when(
              data: (detailedInvoice) {
                if (detailedInvoice.fileUrl == null ||
                    detailedInvoice.fileUrl!.isEmpty) {
                  return const Text("No document URL available.");
                }
                return DocumentViewerWidget(
                  fileUrl: detailedInvoice.fileUrl!,
                  filename: detailedInvoice.originalFilename,
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => const Text(
                "Failed to load document.",
                style: TextStyle(color: Colors.red),
              ),
            ),
            const SizedBox(height: 40), // Bottom padding
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    final date = invoice.uploadedAt;
    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              invoice.originalFilename,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor(
                      invoice.status,
                    ).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    invoice.status.toUpperCase(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: _getStatusColor(invoice.status),
                    ),
                  ),
                ),
                Text(
                  "Uploaded: $dateStr",
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return AppColors.success;
      case 'failed':
        return AppColors.error;
      case 'pending':
        return Colors.orange;
      case 'processing':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }
}
