/// Generic API response wrapper for all backend responses
///
/// All backend endpoints return structured JSON responses.
/// This class provides a type-safe way to handle those responses.
///
/// Example usage:
/// ```dart
/// // Backend returns: {"access_token": "...", "user_id": "123"}
/// final response = ApiResponse<TokenResponse>.fromJson(
///   jsonData,
///   (json) => TokenResponse.fromJson(json),
/// );
///
/// if (response.isSuccess) {
///   print(response.data?.accessToken);
/// } else {
///   print(response.message);  // Error message from server
/// }
/// ```
library;

/// Generic wrapper for all API responses.
///
/// Type parameter [T] represents the data type inside the response
/// Examples: TokenResponse, InvoiceResponse, UserProfile, List[Invoice]
class ApiResponse<T> {
  /// The actual response data (parsed into type T)
  /// null if the response failed or data couldn't be parsed
  final T? data;

  /// HTTP status code from the server (200, 400, 401, 500, etc.)
  final int? statusCode;

  /// Status indicator from backend (e.g., "success", "error")
  final String? status;

  /// Human-readable message from backend
  /// Examples: "Email already registered", "Invalid token"
  final String? message;

  /// Whether the request was successful (statusCode < 400)
  final bool isSuccess;

  ApiResponse({
    this.data,
    this.statusCode,
    this.status,
    this.message,
    required this.isSuccess,
  });

  /// Create ApiResponse from JSON using a parser function
  ///
  /// This is the primary way to create an ApiResponse from backend data.
  /// It automatically determines success/failure based on status codes.
  ///
  /// Parameters:
  /// - [json]: The raw JSON response from backend (dynamic type)
  /// - [parser]: Function that converts JSON to type T
  ///            Example: (json) => TokenResponse.fromJson(json)
  ///
  /// Example:
  /// ```dart
  /// // Backend returns JSON with access_token, user_id, etc.
  /// final apiResponse = ApiResponse[TokenResponse].fromJson(
  ///   response.data,  // From Dio response
  ///   (json) => TokenResponse.fromJson(json),
  /// );
  /// ```
  factory ApiResponse.fromJson(
    dynamic json,
    T Function(dynamic) parser, {
    int? statusCode,
  }) {
    try {
      // Extract status code if provided or from JSON
      int? extractedStatusCode = statusCode;
      if (extractedStatusCode == null && json is Map<String, dynamic>) {
        extractedStatusCode = json['statusCode'] ?? json['status_code'];
      }

      // Determine success based on status code
      // Success = any 2xx status code (< 300)
      // Failure = anything else (3xx, 4xx, 5xx, or null)
      bool isSuccess = extractedStatusCode != null && extractedStatusCode < 300;

      // Try to parse the data using provided parser
      T? parsedData;
      try {
        parsedData = parser(json);
      } catch (e) {
        // If parser fails, data stays null
        // This is ok - we still return a valid ApiResponse
      }

      // Extract message/detail from JSON if available
      String? extractedMessage;
      if (json is Map<String, dynamic>) {
        extractedMessage =
            json['message'] ??
            json['detail'] ??
            json['error'] ??
            json['error_message'];
      }

      return ApiResponse<T>(
        data: parsedData,
        statusCode: extractedStatusCode,
        status: json is Map<String, dynamic> ? json['status'] : null,
        message: extractedMessage,
        isSuccess: isSuccess,
      );
    } catch (e) {
      // If anything goes completely wrong, return error response
      return ApiResponse<T>(
        data: null,
        statusCode: null,
        status: 'error',
        message: 'Failed to parse response: $e',
        isSuccess: false,
      );
    }
  }

  /// Create a successful ApiResponse with data
  ///
  /// Use this for creating responses in tests or local logic
  ///
  /// Example:
  /// ```dart
  /// return ApiResponse[TokenResponse].success(
  ///   data: TokenResponse(...),
  ///   statusCode: 200,
  ///   message: 'Login successful',
  /// );
  /// ```
  factory ApiResponse.success({
    required T data,
    int statusCode = 200,
    String? message,
  }) {
    return ApiResponse<T>(
      data: data,
      statusCode: statusCode,
      status: 'success',
      message: message ?? 'Success',
      isSuccess: true,
    );
  }

  /// Create a failed ApiResponse with error message
  ///
  /// Use this for creating error responses in tests or local logic
  ///
  /// Example:
  /// ```dart
  /// return ApiResponse.error(
  ///   message: 'Email already exists',
  ///   statusCode: 409,
  /// );
  /// ```
  factory ApiResponse.error({
    required String message,
    int statusCode = 400,
    T? data,
  }) {
    return ApiResponse<T>(
      data: data,
      statusCode: statusCode,
      status: 'error',
      message: message,
      isSuccess: false,
    );
  }

  @override
  String toString() {
    return 'ApiResponse<$T>('
        'statusCode: $statusCode, '
        'isSuccess: $isSuccess, '
        'message: $message, '
        'data: $data'
        ')';
  }
}

/// Generic paginated response for list endpoints
///
/// Used for endpoints that return:
/// - items: List of results
/// - total: Total number of items (for pagination)
/// - page: Current page number
/// - pageSize: Items per page
///
/// Example from backend:
/// ```json
/// {
///   "items": [...],
///   "total": 42,
///   "page": 1,
///   "page_size": 10
/// }
/// ```
class PaginatedResponse<T> {
  /// List of items on this page
  final List<T> items;

  /// Total number of items across all pages
  final int total;

  /// Current page number (usually 1-indexed)
  final int page;

  /// Number of items per page
  final int pageSize;

  PaginatedResponse({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  /// Create from JSON response
  ///
  /// Parameters:
  /// - [json]: The JSON response from backend
  /// - [itemParser]: Function to parse each item from JSON
  ///
  /// Example:
  /// ```dart
  /// final paginated = PaginatedResponse.fromJson(
  ///   response.data,
  ///   (item) => Invoice.fromJson(item),
  /// );
  /// ```
  factory PaginatedResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemParser,
  ) {
    // Extract items list - backend might use 'items', 'data', 'results', etc.
    final itemsList =
        json['invoices'] ??
        json['items'] ??
        json['data'] ??
        json['results'] ??
        [];

    final items =
        (itemsList as List?)
            ?.map((item) => itemParser(item as Map<String, dynamic>))
            .toList() ??
        [];

    return PaginatedResponse<T>(
      items: items,
      total: json['total'] ?? items.length,
      page: json['page'] ?? 1,
      // ✅ FIXED: Added 'limit' to match the backend API response.
      pageSize:
          json['limit'] ??
          json['page_size'] ??
          json['pageSize'] ??
          items.length,
    );
  }

  /// Whether there are more pages
  bool get hasNextPage => (page * pageSize) < total;

  /// Calculate next page number
  int get nextPage => page + 1;
}

// ── Example Response Models ──
// These show how to create response models that work with ApiResponse<T>

/// Response from login endpoint
///
/// Backend returns:
/// ```json
/// {
///   "access_token": "eyJ...",
///   "refresh_token": "eyJ...",
///   "user_id": "abc123",
///   "email": "user@example.com"
/// }
/// ```
class TokenResponse {
  final String accessToken;
  final String refreshToken;
  final String userId;
  final String email;

  TokenResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.email,
  });

  /// Parse from JSON (for `ApiResponse<TokenResponse>.fromJson`)
  /// Throws ArgumentError if required fields are missing
  factory TokenResponse.fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) {
      throw ArgumentError('Expected Map, got ${json.runtimeType}');
    }

    // Validate required fields are present
    if (json['access_token'] == null ||
        json['refresh_token'] == null ||
        json['user_id'] == null ||
        json['email'] == null) {
      throw ArgumentError('Missing required fields in TokenResponse');
    }

    return TokenResponse(
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      userId: json['user_id'] as String,
      email: json['email'] as String,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() => {
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'user_id': userId,
    'email': email,
  };

  @override
  String toString() => 'TokenResponse(userId: $userId, email: $email)';
}

/// User profile response
class UserResponse {
  final String id;
  final String email;
  final String? firstName;
  final String? lastName;

  UserResponse({
    required this.id,
    required this.email,
    this.firstName,
    this.lastName,
  });

  /// Parse from JSON (for `ApiResponse<UserResponse>.fromJson`)
  /// Throws ArgumentError if required fields are missing
  factory UserResponse.fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) {
      throw ArgumentError('Expected Map, got ${json.runtimeType}');
    }

    // Validate required fields are present
    if (json['id'] == null || json['email'] == null) {
      throw ArgumentError('Missing required fields in UserResponse');
    }

    return UserResponse(
      id: json['id'] as String,
      email: json['email'] as String,
      firstName: json['first_name'] as String?,
      lastName: json['last_name'] as String?,
    );
  }

  @override
  String toString() => 'UserResponse(id: $id, email: $email)';
}
