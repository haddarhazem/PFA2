import 'package:invoice_scanner/core/network/api_client.dart';
import 'package:invoice_scanner/models/invoice_models.dart';

/// Repository for interacting with the backend Invoice API endpoints.
class InvoiceRepository {
  final ApiClient _apiClient;

  InvoiceRepository(this._apiClient);

  /// Fetch a paginated list of invoices for the current user
  Future<PaginatedInvoiceResponse> getInvoices({
    int page = 1,
    int limit = 20,
    String? status,
  }) async {
    final queryParams = <String, dynamic>{'page': page, 'limit': limit};
    if (status != null) queryParams['status'] = status;

    final response = await _apiClient.get(
      '/api/v1/invoices/',
      queryParameters: queryParams,
    );

    if (response.statusCode == 200) {
      return PaginatedInvoiceResponse.fromJson(response.data);
    } else {
      throw Exception(response.data['detail'] ?? 'Failed to fetch invoices');
    }
  }

  /// Fetch a single invoice's details (including OCR results and download URL)
  Future<InvoiceResponse> getInvoiceById(String id) async {
    final response = await _apiClient.get('/api/v1/invoices/$id');

    if (response.statusCode == 200) {
      return InvoiceResponse.fromJson(response.data);
    } else {
      throw Exception(
        response.data['detail'] ?? 'Failed to fetch invoice details',
      );
    }
  }

  /// Upload a new invoice image to the backend
  Future<InvoiceUploadResponse> uploadInvoice(
    String filePath,
    void Function(int) onProgress,
  ) async {
    final response = await _apiClient.upload(
      '/api/v1/invoices/upload',
      file: filePath,
      onProgress: onProgress,
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return InvoiceUploadResponse.fromJson(response.data);
    } else {
      throw Exception(response.data['detail'] ?? 'Failed to upload invoice');
    }
  }

  /// Delete an invoice by its ID
  Future<void> deleteInvoice(String id) async {
    final response = await _apiClient.delete('/api/v1/invoices/$id');
    if (response.statusCode != 200) {
      throw Exception(response.data['detail'] ?? 'Failed to delete invoice');
    }
  }
}
