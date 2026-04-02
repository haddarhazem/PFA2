import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/providers/app_providers.dart';
import 'package:invoice_scanner/models/invoice_models.dart';

/// Fetches the full details of a specific invoice (including OCR data and file URL)
/// Uses .family to accept the [invoiceId] as an argument from the UI.
final invoiceDetailProvider = FutureProvider.family<InvoiceResponse, String>((
  ref,
  String invoiceId,
) async {
  // Watch the repository provider
  final repository = ref.watch(invoiceRepositoryProvider);
  return repository.getInvoiceById(invoiceId);
});
