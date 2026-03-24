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
      invoiceId: json['invoice_id'] as String,
      originalFilename: json['original_filename'] as String,
      fileUrl: json['file_url'] as String?,
      fileSizeBytes: json['file_size_bytes'] as int,
      mimeType: json['mime_type'] as String,
      status: json['status'] as String,
      classification: json['classification'] as String?,
      ocrResult: json['ocr_result'] as Map<String, dynamic>?,
      uploadedAt: DateTime.parse(json['uploaded_at'] as String),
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
  final String message;

  InvoiceUploadResponse({required this.invoiceId, required this.message});

  factory InvoiceUploadResponse.fromJson(Map<String, dynamic> json) {
    return InvoiceUploadResponse(
      invoiceId: json['invoice_id'] as String,
      message: json['message'] as String,
    );
  }
}
