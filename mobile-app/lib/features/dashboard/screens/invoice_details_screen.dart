import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/models/invoice_models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../controllers/invoice_detail_provider.dart';
import '../widgets/ocr_data_widget.dart';
import '../widgets/invoice_edit_form_widget.dart';
import '../widgets/document_viewer_widget.dart';
import '../../../core/providers/app_providers.dart';
import '../../../controllers/invoice_list_controller.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/network/api_client.dart';
import '../../../services/token_storage_service.dart';

class InvoiceDetailsScreen extends ConsumerStatefulWidget {
  final InvoiceResponse invoice;

  const InvoiceDetailsScreen({super.key, required this.invoice});

  @override
  ConsumerState<InvoiceDetailsScreen> createState() =>
      _InvoiceDetailsScreenState();
}

class _InvoiceDetailsScreenState extends ConsumerState<InvoiceDetailsScreen> {
  // ========================================
  // SCRUM-118a: Toggle state for edit mode
  // ========================================
  late bool isEditMode = false;
  bool _isExporting = false;

  void _toggleEditMode() {
    setState(() {
      isEditMode = !isEditMode;
    });
  }

  void _cancelEdit() {
    setState(() {
      isEditMode = false;
    });
  }

  // ========================================
  // Verify Invoice Functionality
  // ========================================
  Future<void> _verifyInvoice() async {
    final currentInvoice =
        ref.read(invoiceDetailProvider(widget.invoice.invoiceId)).value ??
        widget.invoice;

    if (currentInvoice.ocrResult == null) return;

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const Center(child: CircularProgressIndicator()),
      );

      // Send a minimal payload to trigger the backend verification status
      final correctedData = <String, dynamic>{
        'total_amount': currentInvoice.ocrResult!['total_amount'] ?? 0.0,
      };

      final notifier = ref.read(
        updateInvoiceProvider(widget.invoice.invoiceId).notifier,
      );
      await notifier.updateInvoice(
        invoiceId: widget.invoice.invoiceId,
        correctedData: correctedData,
      );

      if (mounted) Navigator.pop(context); // Pop loading spinner
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invoice verified successfully!'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context); // Pop loading spinner
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Verification failed: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  // ========================================
  // Export XML Functionality
  // ========================================
  Future<void> _exportToXML() async {
    setState(() => _isExporting = true);
    try {
      // Use the central API client to inherit auth tokens
      final client = ApiClient(TokenStorageService());

      // Fetch XML as raw text
      final response = await client.get(
        '/api/v1/invoices/${widget.invoice.invoiceId}/export/xml',
        options: Options(responseType: ResponseType.plain),
      );

      if (response.statusCode == 200) {
        final xmlString = response.data.toString();

        // Save to temporary directory
        final tempDir = await getTemporaryDirectory();
        final file = File(
          '${tempDir.path}/invoice_${widget.invoice.invoiceId}.xml',
        );
        await file.writeAsString(xmlString);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('XML generated! Opening share sheet...'),
              backgroundColor: AppColors.success,
            ),
          );
        }

        // Trigger native share sheet
        await Share.shareXFiles([
          XFile(file.path),
        ], text: 'TEIF 2026 XML Export');
      } else {
        throw Exception(
          'Failed to download XML. Status: ${response.statusCode}',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export failed: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  // ========================================
  // Delete Invoice Functionality
  // ========================================
  Future<void> _confirmDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Invoice'),
        content: const Text(
          'Are you sure you want to delete this invoice? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => const Center(child: CircularProgressIndicator()),
        );

        final repo = ref.read(invoiceRepositoryProvider);
        await repo.deleteInvoice(widget.invoice.invoiceId);

        // Remove locally from dashboard list
        ref
            .read(invoiceListControllerProvider.notifier)
            .removeInvoiceLocally(widget.invoice.invoiceId);

        if (mounted) Navigator.pop(context); // Pop loading spinner
        if (mounted) {
          Navigator.pop(context); // Pop details screen
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Invoice deleted successfully'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } catch (e) {
        if (mounted) Navigator.pop(context); // Pop loading spinner
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete: $e'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoiceDetailAsync = ref.watch(
      invoiceDetailProvider(widget.invoice.invoiceId),
    );

    // Use the freshly fetched detailed invoice if available, fallback to the initial widget.invoice
    final currentInvoice = invoiceDetailAsync.value ?? widget.invoice;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          isEditMode ? "Edit Invoice" : "Invoice Details",
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.grey.shade200, height: 1.0),
        ),
        // ========================================
        // SCRUM-118a: Show edit button in read mode
        // ========================================
        actions: [
          if (!isEditMode) ...[
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: "Refresh Status",
              onPressed: () => ref.invalidate(
                invoiceDetailProvider(widget.invoice.invoiceId),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
              tooltip: "Delete Invoice",
              onPressed: _confirmDelete,
            ),
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: "Edit Invoice",
              onPressed: _toggleEditMode,
            ),
          ],
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderCard(currentInvoice),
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

            // ========================================
            // SCRUM-118a: Show different widgets
            // based on mode (read vs edit)
            // ========================================
            invoiceDetailAsync.when(
              data: (detailedInvoice) {
                if (detailedInvoice.ocrResult == null) {
                  return const Text("No OCR data available yet.");
                }

                // Read Mode: Show OCR data as text
                if (!isEditMode) {
                  return OcrDataWidget(ocrResult: detailedInvoice.ocrResult!);
                }

                // Edit Mode: Show editable form
                return InvoiceEditFormWidget(
                  ocrResult: detailedInvoice.ocrResult!,
                  invoiceId: widget.invoice.invoiceId,
                  onSaveSuccess: _cancelEdit,
                  onCancel: _cancelEdit,
                );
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

            // ========================================
            // Verify Button (Bottom of screen)
            // ========================================
            if (!isEditMode &&
                currentInvoice.status.toLowerCase() == 'completed') ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _verifyInvoice,
                  icon: const Icon(Icons.verified),
                  label: const Text('Verify Invoice Data'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ],

            // ========================================
            // Export XML Button (Visible only if verified/corrected)
            // ========================================
            if (!isEditMode &&
                (currentInvoice.status.toLowerCase() == 'verified' ||
                    currentInvoice.status.toLowerCase() == 'corrected')) ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isExporting ? null : _exportToXML,
                  icon: _isExporting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.primary,
                            ),
                          ),
                        )
                      : const Icon(Icons.description),
                  label: Text(
                    _isExporting
                        ? 'Exporting...'
                        : 'Export to XML (TEIF 2026 Ready)',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary, width: 2),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: AppColors.primary.withValues(alpha: 0.05),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 40), // Bottom padding
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard(InvoiceResponse currentInvoice) {
    final date = currentInvoice.uploadedAt;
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
              currentInvoice.originalFilename,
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
                      currentInvoice.status,
                    ).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    currentInvoice.status.toUpperCase(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: _getStatusColor(currentInvoice.status),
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
      case 'corrected':
      case 'verified':
        return AppColors.success;
      default:
        return Colors.grey;
    }
  }
}
