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

// ============================================
// SCRUM-122b: Update Invoice Mutation
// ============================================

/// Notifier class for handling invoice update mutations
/// Manages the state of updating invoice data (loading, success, error)
class UpdateInvoiceNotifier extends StateNotifier<AsyncValue<InvoiceResponse>> {
  final Ref ref;

  UpdateInvoiceNotifier(this.ref) : super(const AsyncValue.loading());

  /// Update invoice with corrected data
  /// Calls backend PATCH endpoint and updates state
  Future<InvoiceResponse> updateInvoice({
    required String invoiceId,
    required Map<String, dynamic> correctedData,
  }) async {
    // Set loading state
    state = const AsyncValue.loading();

    try {
      // Get repository from ref
      final repository = ref.read(invoiceRepositoryProvider);

      // Call PATCH endpoint
      final updatedInvoice = await repository.updateInvoiceData(
        invoiceId,
        correctedData,
      );

      // Update state with success
      state = AsyncValue.data(updatedInvoice);

      // Invalidate the SPECIFIC detail provider with this invoiceId
      // This forces it to refetch the latest data from backend
      ref.invalidate(invoiceDetailProvider(invoiceId));

      return updatedInvoice;
    } catch (error, stackTrace) {
      // Update state with error
      state = AsyncValue.error(error, stackTrace);
      rethrow; // Re-throw so UI can handle it
    }
  }
}

/// Mutation provider for updating invoice data
/// Allows UI to trigger updates and access loading/error states
final updateInvoiceProvider =
    StateNotifierProvider.family<
      UpdateInvoiceNotifier,
      AsyncValue<InvoiceResponse>,
      String
    >((ref, invoiceId) {
      return UpdateInvoiceNotifier(ref);
    });
