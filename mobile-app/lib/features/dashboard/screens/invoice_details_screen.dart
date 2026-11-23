import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/models/invoice_models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/formatters.dart';
import '../../../core/widgets/invoice_status.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/stud_row.dart';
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
  bool _isVerifying = false;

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

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ========================================
  // Verify Invoice Functionality
  // ========================================
  Future<void> _verifyInvoice() async {
    final currentInvoice =
        ref.read(invoiceDetailProvider(widget.invoice.invoiceId)).value ??
        widget.invoice;

    if (currentInvoice.ocrResult == null) return;

    setState(() => _isVerifying = true);
    try {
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

      if (mounted) _toast('Invoice verified. You can export it now.');
    } catch (e) {
      if (mounted) _toast("Couldn't verify the invoice: $e");
    } finally {
      if (mounted) setState(() => _isVerifying = false);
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
      if (mounted) _toast("Couldn't export the XML: $e");
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  // ========================================
  // Delete Invoice Functionality
  // ========================================
  Future<void> _confirmDelete() async {
    final p = AppPalette.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this invoice?'),
        content: const Text(
          'The document and its extracted data are removed for good.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: p.attention),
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
          _toast('Invoice deleted');
        }
      } catch (e) {
        if (mounted) Navigator.pop(context); // Pop loading spinner
        if (mounted) _toast("Couldn't delete the invoice: $e");
      }
    }
  }

  String _titleFor(InvoiceResponse invoice) {
    final vendor = invoice.ocrResult?['vendor_name']?.toString().trim();
    const unknown = {'', 'unknown', 'unknown vendor', 'null'};
    if (vendor != null && !unknown.contains(vendor.toLowerCase())) {
      return vendor;
    }
    return 'Invoice';
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final invoiceDetailAsync = ref.watch(
      invoiceDetailProvider(widget.invoice.invoiceId),
    );

    // Use the freshly fetched detailed invoice if available
    final currentInvoice = invoiceDetailAsync.value ?? widget.invoice;
    final stage = InvoiceStage.fromApi(currentInvoice.status);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.cobalt,
        foregroundColor: p.onCobalt,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: t.titleLarge?.copyWith(color: p.onCobalt),
        title: Text(
          isEditMode ? 'Edit invoice' : _titleFor(currentInvoice),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (!isEditMode) ...[
            if (stage.isWorking)
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh status',
                onPressed: () => ref.invalidate(
                  invoiceDetailProvider(widget.invoice.invoiceId),
                ),
              ),
            if (currentInvoice.ocrResult != null)
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit invoice',
                onPressed: _toggleEditMode,
              ),
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (value) {
                if (value == 'refresh') {
                  ref.invalidate(
                    invoiceDetailProvider(widget.invoice.invoiceId),
                  );
                } else if (value == 'delete') {
                  _confirmDelete();
                }
              },
              itemBuilder: (_) => [
                if (!stage.isWorking)
                  const PopupMenuItem(value: 'refresh', child: Text('Refresh')),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete invoice',
                    style: TextStyle(color: p.attention),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: isEditMode ? null : _buildActionBar(stage),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _buildBand(currentInvoice, stage, isEditMode),
          if (!isEditMode)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: _DocumentLink(
                invoice: currentInvoice,
                loading:
                    invoiceDetailAsync.isLoading &&
                    !invoiceDetailAsync.hasValue,
              ),
            ),
          const SizedBox(height: 24),

          // ========================================
          // SCRUM-118a: read mode vs edit mode
          // ========================================
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: invoiceDetailAsync.when(
              data: (detailedInvoice) {
                if (detailedInvoice.ocrResult == null) {
                  return _Note(
                    text: stage.isFailure
                        ? 'No data could be extracted from this document.'
                        : 'The extracted data appears here once reading is done.',
                  );
                }
                if (!isEditMode) {
                  return OcrDataWidget(
                    ocrResult: detailedInvoice.ocrResult!,
                    showTotal: false,
                  );
                }
                return InvoiceEditFormWidget(
                  ocrResult: detailedInvoice.ocrResult!,
                  invoiceId: widget.invoice.invoiceId,
                  onSaveSuccess: _cancelEdit,
                  onCancel: _cancelEdit,
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, stack) {
                debugPrint('Invoice detail load failed: $err');
                return const _Note(
                  text:
                      "Couldn't load this invoice. Check your connection and tap Refresh.",
                  alert: true,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// The cobalt band: where the invoice stands, and the number that matters.
  Widget _buildBand(InvoiceResponse invoice, InvoiceStage stage, bool editing) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final ocr = invoice.ocrResult;
    final total = parseAmount(ocr?['total_amount']);
    final tva = parseAmount(ocr?['tva_amount']);
    final rawCurrency = ocr?['currency']?.toString().trim() ?? '';
    final currency = rawCurrency.isEmpty ? 'TND' : rawCurrency;
    const tabular = [FontFeature.tabularFigures()];

    return Container(
      color: p.cobalt,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Iron studs on the cobalt door.
              StudRow(
                stage: stage,
                size: 10,
                reachedColor: const Color(0xFF101820),
                emptyColor: p.onCobalt.withValues(alpha: 0.35),
                failureColor: p.onCobalt,
              ),
              const SizedBox(width: 12),
              Text(
                stage.label,
                style: t.titleMedium?.copyWith(color: p.onCobalt),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            stage.hint,
            style: t.bodyMedium?.copyWith(color: p.onCobaltMuted),
          ),
          if (total != null && !editing) ...[
            const SizedBox(height: 20),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: formatAmount(total),
                    style: t.displaySmall?.copyWith(
                      color: p.onCobalt,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -1,
                      fontFeatures: tabular,
                    ),
                  ),
                  TextSpan(
                    text: '  $currency',
                    style: t.titleMedium?.copyWith(color: p.onCobaltMuted),
                  ),
                ],
              ),
            ),
            if (tva != null)
              Text(
                'including TVA ${formatAmount(tva)} $currency',
                style: t.bodyMedium?.copyWith(
                  color: p.onCobaltMuted,
                  fontFeatures: tabular,
                ),
              ),
          ],
          const SizedBox(height: 12),
          Text(
            'Uploaded ${formatDate(invoice.uploadedAt.toLocal())}',
            style: t.bodySmall?.copyWith(color: p.onCobaltMuted),
          ),
        ],
      ),
    );
  }

  /// The one next step, pinned where the thumb is.
  Widget? _buildActionBar(InvoiceStage stage) {
    final p = AppPalette.of(context);
    final Widget button;
    if (stage == InvoiceStage.toReview) {
      button = FilledButton.icon(
        onPressed: _isVerifying ? null : _verifyInvoice,
        icon: _isVerifying ? const _ButtonSpinner() : const Icon(Icons.check),
        label: Text(_isVerifying ? 'Verifying…' : 'Verify invoice'),
      );
    } else if (stage == InvoiceStage.verified) {
      button = FilledButton.icon(
        onPressed: _isExporting ? null : _exportToXML,
        icon: _isExporting
            ? const _ButtonSpinner()
            : const Icon(Icons.ios_share),
        label: Text(_isExporting ? 'Preparing XML…' : 'Export TEIF XML'),
      );
    } else {
      return null;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.ground,
        border: Border(top: BorderSide(color: p.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Pressable(
            child: SizedBox(width: double.infinity, child: button),
          ),
        ),
      ),
    );
  }
}

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: AppPalette.of(context).inkMuted,
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, this.alert = false});

  final String text;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surfaceSunk,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: alert ? p.attention : p.inkMuted,
        ),
      ),
    );
  }
}

/// The original document, one tap away from the numbers being checked.
class _DocumentLink extends StatelessWidget {
  const _DocumentLink({required this.invoice, required this.loading});

  final InvoiceResponse invoice;
  final bool loading;

  void _open(BuildContext context, String url) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: Text(
              invoice.originalFilename,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: DocumentViewerWidget(
              fileUrl: url,
              filename: invoice.originalFilename,
              height: double.infinity,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final url = invoice.fileUrl;
    final available = url != null && url.isNotEmpty;
    final isPdf = invoice.originalFilename.toLowerCase().endsWith('.pdf');

    final String subtitle;
    if (loading) {
      subtitle = 'Loading…';
    } else if (available) {
      subtitle = invoice.originalFilename;
    } else {
      subtitle = 'Not available for this invoice';
    }

    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: available ? () => _open(context, url) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(
                isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
                color: p.cobaltText,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Original document',
                      style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall,
                    ),
                  ],
                ),
              ),
              if (available) Icon(Icons.chevron_right, color: p.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}
