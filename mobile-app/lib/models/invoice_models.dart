/// Model representing an invoice from the backend.
/// Supports both the list item format and the detailed format.
class InvoiceResponse {
  final String invoiceId;
  final String originalFilename;
  final String? fileUrl; // Only present in GET /{id} (detail response)
  final int fileSizeBytes;
  final String mimeType;
  final String status;
  final String? classification;
  final Map<String, dynamic>? ocrResult; // Only present in GET /{id}
  final DateTime uploadedAt;
  final DateTime? processedAt;

  InvoiceResponse({
    required this.invoiceId,
    required this.originalFilename,
    this.fileUrl,
    required this.fileSizeBytes,
    required this.mimeType,
    required this.status,
    this.classification,
    this.ocrResult,
    required this.uploadedAt,
    this.processedAt,
  });

  factory InvoiceResponse.fromJson(Map<String, dynamic> json) {
    return InvoiceResponse(
      invoiceId: (json['invoice_id'] as String?) ?? '',
      originalFilename: (json['original_filename'] as String?) ?? '',
      fileUrl: json['file_url'] as String?,
      fileSizeBytes: json['file_size_bytes'] is String
          ? int.parse(json['file_size_bytes'] as String)
          : (json['file_size_bytes'] as int?) ?? 0,
      mimeType: (json['mime_type'] as String?) ?? 'application/octet-stream',
      status: (json['status'] as String?) ?? 'pending',
      classification: json['classification'] as String?,
      ocrResult: json['ocr_result'] as Map<String, dynamic>?,
      uploadedAt: json['uploaded_at'] != null
          ? DateTime.parse(json['uploaded_at'] as String)
          : DateTime.now(),
      processedAt: json['processed_at'] != null
          ? DateTime.parse(json['processed_at'] as String)
          : null,
    );
  }
}

/// Model representing a paginated list of invoices (GET /api/v1/invoices)
class PaginatedInvoiceResponse {
  final List<InvoiceResponse> invoices;
  final int total;
  final int page;
  final int limit;
  final int pages;

  PaginatedInvoiceResponse({
    required this.invoices,
    required this.total,
    required this.page,
    required this.limit,
    required this.pages,
  });

  factory PaginatedInvoiceResponse.fromJson(Map<String, dynamic> json) {
    return PaginatedInvoiceResponse(
      invoices: (json['invoices'] as List)
          .map((e) => InvoiceResponse.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: json['total'] as int,
      page: json['page'] as int,
      limit: json['limit'] as int,
      pages: json['pages'] as int,
    );
  }
}

/// Model representing the response after successfully uploading an invoice
class InvoiceUploadResponse {
  final String invoiceId;
  final String originalFilename;
  final int fileSizeBytes;
  final String mimeType;
  final String status;
  final String uploadedAt;
  final String message;

  InvoiceUploadResponse({
    required this.invoiceId,
    required this.originalFilename,
    required this.fileSizeBytes,
    required this.mimeType,
    required this.status,
    required this.uploadedAt,
    required this.message,
  });

  factory InvoiceUploadResponse.fromJson(Map<String, dynamic> json) {
    return InvoiceUploadResponse(
      invoiceId: json['invoice_id'] as String,
      originalFilename: json['original_filename'] as String,
      fileSizeBytes: _parseFileSizeBytes(json['file_size_bytes']),
      mimeType: json['mime_type'] as String,
      status: json['status'] as String,
      uploadedAt: json['uploaded_at'] as String,
      message: json['message'] as String,
    );
  }

  /// Helper to parse file_size_bytes which might be String or int from backend
  static int _parseFileSizeBytes(dynamic value) {
    if (value is int) {
      return value;
    } else if (value is String) {
      return int.parse(value);
    } else {
      throw FormatException(
        'file_size_bytes must be int or String, got ${value.runtimeType}',
      );
    }
  }

  @override
  String toString() {
    return 'InvoiceUploadResponse(id: $invoiceId, file: $originalFilename, size: $fileSizeBytes bytes, status: $status)';
  }
}
