import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/providers/app_providers.dart';
import 'package:invoice_scanner/models/invoice_models.dart';

/// Manages the state of the invoice dashboard list, including pagination.
class InvoiceListController extends AsyncNotifier<List<InvoiceResponse>> {
  int _currentPage = 1;
  bool _hasMore = true;
  static const int _limit = 20;

  @override
  Future<List<InvoiceResponse>> build() async {
    return _fetchInvoices(page: 1);
  }

  Future<List<InvoiceResponse>> _fetchInvoices({required int page}) async {
    final repository = ref.read(invoiceRepositoryProvider);
    final response = await repository.getInvoices(page: page, limit: _limit);

    _hasMore = response.page < response.pages;
    _currentPage = response.page;

    return response.invoices;
  }

  /// Load the next page of invoices (for infinite scrolling)
  Future<void> loadMore() async {
    if (state.isLoading || !_hasMore) return;

    final currentInvoices = state.value ?? [];
    state = const AsyncValue.loading();

    try {
      final newInvoices = await _fetchInvoices(page: _currentPage + 1);
      state = AsyncValue.data([...currentInvoices, ...newInvoices]);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Optimistically remove an invoice from the list after successful deletion
  void removeInvoiceLocally(String invoiceId) {
    if (state.value == null) return;
    final currentInvoices = state.value!;
    state = AsyncValue.data(
      currentInvoices.where((inv) => inv.invoiceId != invoiceId).toList(),
    );
  }

  /// Refresh the list completely (useful for pull-to-refresh or after a new upload)
  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchInvoices(page: 1));
  }
}

/// Global provider for the InvoiceListController
final invoiceListControllerProvider =
    AsyncNotifierProvider<InvoiceListController, List<InvoiceResponse>>(() {
      return InvoiceListController();
    });
