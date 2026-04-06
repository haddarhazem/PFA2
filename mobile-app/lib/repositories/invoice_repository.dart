import 'dart:convert';
import 'package:flutter/foundation.dart';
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
    try {
      debugPrint('📤 Starting upload: $filePath');

      final response = await _apiClient.upload(
        '/api/v1/invoices/upload',
        file: filePath,
        onProgress: onProgress,
      );

      debugPrint(
        '📥 Response received - StatusCode: ${response.statusCode}, DataType: ${response.data.runtimeType}',
      );
      debugPrint('📥 Response data: ${response.data}');

      if (response.statusCode == 201 || response.statusCode == 200) {
        // Handle different response formats
        Map<String, dynamic> responseData;

        if (response.data is Map<String, dynamic>) {
          // Already a Map - use directly
          responseData = response.data as Map<String, dynamic>;
        } else if (response.data is Map) {
          // Generic Map - convert to Map<String, dynamic>
          responseData = (response.data as Map).cast<String, dynamic>();
        } else if (response.data is String) {
          // String response - attempt JSON decode
          debugPrint('⚠️ Response is String, attempting JSON decode...');
          try {
            responseData =
                jsonDecode(response.data as String) as Map<String, dynamic>;
          } catch (e) {
            debugPrint('❌ Failed to decode String response as JSON: $e');
            throw FormatException('Failed to parse JSON response: $e');
          }
        } else {
          // Unknown type
          final actualData = response.data;
          debugPrint(
            '❌ Invalid response type: got ${response.data.runtimeType}, data: $actualData',
          );
          throw FormatException(
            'Invalid response format: expected Map or String, got ${response.data.runtimeType}. Data: $actualData',
          );
        }

        debugPrint('✅ Parsing response data...');
        return InvoiceUploadResponse.fromJson(responseData);
      } else {
        // Extract error detail from response
        String detail = 'Upload failed';

        if (response.data is Map) {
          final errorData = response.data as Map;
          detail = errorData['detail'] ?? detail;
        }

        debugPrint(
          '❌ Upload failed with status ${response.statusCode}: $detail',
        );

        throw Exception(
          'Upload failed with status ${response.statusCode}: $detail',
        );
      }
    } on FormatException catch (e) {
      debugPrint('❌ Format error: $e');
      rethrow;
    } catch (e, stackTrace) {
      debugPrint('❌ Upload error: $e');
      debugPrint('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Delete an invoice by its ID
  Future<void> deleteInvoice(String id) async {
    final response = await _apiClient.delete('/api/v1/invoices/$id');
    if (response.statusCode != 200) {
      throw Exception(response.data['detail'] ?? 'Failed to delete invoice');
    }
  }

  /// ========================================
  /// SCRUM-118b: Update invoice with user corrections
  /// ========================================
  /// Update invoice OCR data with user corrections
  /// Sends corrected data (vendor, date, amounts, etc.) to backend
  Future<InvoiceResponse> updateInvoiceData(
    String invoiceId,
    Map<String, dynamic> correctedData,
  ) async {
    final response = await _apiClient.patch(
      '/api/v1/invoices/$invoiceId/data',
      data: correctedData,
    );

    if (response.statusCode == 200) {
      return InvoiceResponse.fromJson(response.data);
    } else if (response.statusCode == 401) {
      throw Exception('Unauthorized: Please log in again');
    } else if (response.statusCode == 404) {
      throw Exception('Invoice not found');
    } else if (response.statusCode == 422) {
      throw Exception(
        response.data['detail'] ?? 'Invalid data: Please check your input',
      );
    } else {
      throw Exception(response.data['detail'] ?? 'Failed to update invoice');
    }
  }
}
