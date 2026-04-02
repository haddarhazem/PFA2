import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/providers/app_providers.dart';
import 'package:invoice_scanner/models/invoice_models.dart';

/// Manages the state of the invoice dashboard list, including pagination.
class InvoiceListController extends AsyncNotifier<List<InvoiceResponse>> {
  int _currentPage = 1;
  bool _hasMore = true;
  static const int _limit = 20;
  Timer? _pollingTimer;

  @override
  Future<List<InvoiceResponse>> build() async {
    // Ensure the timer is cancelled if this provider is disposed
    ref.onDispose(() {
      _stopPolling();
    });

    return _fetchInvoices(page: 1);
  }

  Future<List<InvoiceResponse>> _fetchInvoices({required int page}) async {
    final repository = ref.read(invoiceRepositoryProvider);
    final response = await repository.getInvoices(page: page, limit: _limit);

    _hasMore = response.page < response.pages;
    _currentPage = response.page;

    _evaluatePolling(response.invoices);

    return response.invoices;
  }

  void _evaluatePolling(List<InvoiceResponse> invoices) {
    // Check if ANY invoice is currently processing or pending
    final needsPolling = invoices.any(
      (inv) =>
          inv.status.toLowerCase() == 'processing' ||
          inv.status.toLowerCase() == 'pending',
    );

    if (needsPolling) {
      _startPolling();
    } else {
      _stopPolling();
    }
  }

  void _startPolling() {
    // Cancel any existing timer to prevent overlapping timers
    _pollingTimer?.cancel();

    _pollingTimer = Timer(const Duration(seconds: 5), () async {
      try {
        // Fetch silently in the background
        final repository = ref.read(invoiceRepositoryProvider);
        final response = await repository.getInvoices(page: 1, limit: _limit);

        // Update the state silently without triggering a loading spinner
        state = AsyncValue.data(response.invoices);

        _evaluatePolling(response.invoices);
      } catch (e) {
        _stopPolling();
      }
    });
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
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
