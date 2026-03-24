/// Custom exception classes for standardized API error handling
///
/// These exceptions allow us to differentiate between different types of errors:
/// - Network errors (no internet, timeout, DNS failure)
/// - Server errors (5xx responses)
/// - Validation/Client errors (4xx responses)
/// - Timeout errors (request took too long)
///
/// Benefits:
/// - Clean error handling in UI layer
/// - Type-safe error catching (catch specific exception types)
/// - User-friendly error messages
/// - Centralized error definitions

/// Base exception class for all API-related errors
abstract class AppException implements Exception {
  final String message;

  AppException({required this.message});

  @override
  String toString() => message;
}

/// Thrown when there are network/connectivity issues
///
/// Examples:
/// - No internet connection
/// - Connection timeout (couldn't reach server)
/// - DNS resolution failed
/// - Socket exception
///
/// User should see: "Check your internet connection"
/// Suggestion: Show "Retry" button
class AppNetworkException extends AppException {
  AppNetworkException({
    String message = 'Network error. Please check your internet connection.',
  }) : super(message: message);
}

/// Thrown when the server returns a 5xx error
///
/// Examples:
/// - 500 Internal Server Error
/// - 502 Bad Gateway
/// - 503 Service Unavailable
/// - 504 Gateway Timeout
///
/// What it means: Backend is broken/having issues
/// User should see: "Server error. Please try again later."
/// Suggestion: Show "Retry" button with exponential backoff
class AppServerException extends AppException {
  final int? statusCode;

  AppServerException({
    String message = 'Server error. Please try again later.',
    this.statusCode,
  }) : super(message: message);
}

/// Thrown when there are validation or client errors (4xx)
///
/// Examples:
/// - 400 Bad Request (malformed JSON)
/// - 401 Unauthorized (invalid/expired token)
/// - 403 Forbidden (no permission)
/// - 404 Not Found (endpoint doesn't exist)
/// - 409 Conflict (email already registered)
/// - 422 Unprocessable Entity (validation failed)
///
/// What it means: Client sent bad request or auth failed
/// User should see: Specific error message from server
/// e.g., "Email already registered", "Invalid password format"
class AppValidationException extends AppException {
  final int? statusCode;

  AppValidationException({
    String message = 'Validation error. Please check your input.',
    this.statusCode,
  }) : super(message: message);
}

/// Thrown when a request times out (no response within specified time)
///
/// Example: User on slow WiFi, 30 seconds pass with no response
///
/// User should see: "Request took too long. Please try again."
/// Suggestion: Allow user to retry or cancel
class AppTimeoutException extends AppException {
  AppTimeoutException({String message = 'Request timeout. Please try again.'})
    : super(message: message);
}
