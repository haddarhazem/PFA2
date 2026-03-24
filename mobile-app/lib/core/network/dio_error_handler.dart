import 'dart:io';
import 'package:dio/dio.dart';
import 'exceptions.dart';

/// Utility class to convert Dio errors into our custom app exceptions
///
/// This handler:
/// - Catches all types of Dio errors
/// - Analyzes the error type
/// - Parses server responses
/// - Throws appropriate custom exceptions
///
/// Why?
/// - Centralizes error handling logic
/// - Makes UI code clean (only catches AppException types)
/// - Consistent error messages across the app
/// - Easy to modify error handling in one place
class DioErrorHandler {
  /// Convert DioException to AppException
  ///
  /// This is the main method you'll call in your ApiClient interceptor
  /// or in catch blocks
  ///
  /// Example:
  /// ```dart
  /// try {
  ///   var response = await dio.post('/auth/login', data: {...});
  /// } on DioException catch (e) {
  ///   throw DioErrorHandler.handle(e);
  /// }
  /// ```
  static AppException handle(DioException error) {
    // Different error types in Dio
    switch (error.type) {
      // ── CONNECTION ERRORS ──
      case DioExceptionType.connectionTimeout:
        return AppNetworkException(
          message: 'Connection timeout. Please check your internet.',
        );

      case DioExceptionType.sendTimeout:
        return AppNetworkException(
          message: 'Request took too long to send. Please try again.',
        );

      case DioExceptionType.receiveTimeout:
        return AppTimeoutException(
          message: 'Server took too long to respond. Please try again.',
        );

      // ── CONNECTION FAILED (no internet) ──
      case DioExceptionType.connectionError:
        return AppNetworkException(
          message: 'Failed to connect. Check your internet connection.',
        );

      // ── RESPONSE ERRORS (server returned a response) ──
      case DioExceptionType.badResponse:
        return _handleBadResponse(error.response);

      // ── UNKNOWN/OTHER ERRORS ──
      case DioExceptionType.unknown:
        // This catches socket exceptions, certificate errors, etc.
        if (error.error is SocketException) {
          return AppNetworkException(
            message: 'Network error. Please check your connection.',
          );
        }
        return AppNetworkException(
          message:
              error.message ??
              'An unexpected error occurred. Please try again.',
        );

      // ── CANCEL (user cancelled the request) ──
      case DioExceptionType.cancel:
        return AppNetworkException(message: 'Request was cancelled.');

      // ── DEFAULT ──
      default:
        return AppNetworkException(
          message: error.message ?? 'An unknown error occurred.',
        );
    }
  }

  /// Handle responses with error status codes (4xx, 5xx)
  ///
  /// This method:
  /// - Checks the status code
  /// - Parses the response body for error messages
  /// - Throws appropriate exception
  static AppException _handleBadResponse(Response? response) {
    if (response == null) {
      return AppServerException();
    }

    final statusCode = response.statusCode ?? 0;
    final responseData = response.data;

    // Extract error message from response
    // Backend should return JSON like: {"detail": "Email already exists"}
    String? errorMessage;
    if (responseData is Map<String, dynamic>) {
      errorMessage = responseData['detail'] ?? responseData['message'];
    }

    // 4xx errors - client's fault
    if (statusCode >= 400 && statusCode < 500) {
      // Special cases for common errors
      switch (statusCode) {
        case 400:
          return AppValidationException(
            message: errorMessage ?? 'Invalid request format.',
            statusCode: statusCode,
          );

        case 401:
          return AppValidationException(
            message: 'Unauthorized. Please login again.',
            statusCode: statusCode,
          );

        case 403:
          return AppValidationException(
            message: 'You do not have permission to do this.',
            statusCode: statusCode,
          );

        case 404:
          return AppValidationException(
            message: 'Resource not found.',
            statusCode: statusCode,
          );

        case 409:
          return AppValidationException(
            message: errorMessage ?? 'This resource already exists.',
            statusCode: statusCode,
          );

        case 422:
          return AppValidationException(
            message: errorMessage ?? 'Please check your input and try again.',
            statusCode: statusCode,
          );

        default:
          return AppValidationException(
            message: errorMessage ?? 'Validation error. Please try again.',
            statusCode: statusCode,
          );
      }
    }

    // 5xx errors - server's fault
    if (statusCode >= 500) {
      return AppServerException(
        message: errorMessage ?? 'Server error. Please try again later.',
        statusCode: statusCode,
      );
    }

    // Other status codes
    return AppServerException(
      message: errorMessage ?? 'An error occurred. Please try again.',
      statusCode: statusCode,
    );
  }
}
