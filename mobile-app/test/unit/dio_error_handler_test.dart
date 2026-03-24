import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:invoice_scanner/core/network/exceptions.dart';
import 'package:invoice_scanner/core/network/dio_error_handler.dart';

void main() {
  group('DioErrorHandler Tests', () {
    test('handles connection timeout', () {
      // Arrange
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.connectionTimeout,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppNetworkException>());
      expect(exception.message, contains('Connection timeout'));
    });

    test('handles send timeout', () {
      // Arrange
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.sendTimeout,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppNetworkException>());
      expect(exception.message, contains('too long to send'));
    });

    test('handles receive timeout', () {
      // Arrange
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.receiveTimeout,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppTimeoutException>());
      expect(exception.message, contains('took too long'));
    });

    test('handles connection error (no internet)', () {
      // Arrange
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.connectionError,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppNetworkException>());
      expect(exception.message, contains('Failed to connect'));
    });

    test('handles 400 Bad Request', () {
      // Arrange
      final response = Response(
        requestOptions: RequestOptions(path: '/test'),
        statusCode: 400,
        data: {'detail': 'Invalid JSON format'},
      );
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: response,
        type: DioExceptionType.badResponse,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppValidationException>());
      expect(exception.message, contains('Invalid JSON format'));
    });

    test('handles 401 Unauthorized', () {
      // Arrange
      final response = Response(
        requestOptions: RequestOptions(path: '/test'),
        statusCode: 401,
      );
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: response,
        type: DioExceptionType.badResponse,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppValidationException>());
      expect(exception.message, contains('Unauthorized'));
    });

    test('handles 409 Conflict (email already exists)', () {
      // Arrange
      final response = Response(
        requestOptions: RequestOptions(path: '/test'),
        statusCode: 409,
        data: {'detail': 'Email already registered'},
      );
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: response,
        type: DioExceptionType.badResponse,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppValidationException>());
      expect(exception.message, contains('Email already registered'));
      expect((exception as AppValidationException).statusCode, 409);
    });

    test('handles 422 Unprocessable Entity', () {
      // Arrange
      final response = Response(
        requestOptions: RequestOptions(path: '/test'),
        statusCode: 422,
        data: {'message': 'Password must be at least 8 characters'},
      );
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: response,
        type: DioExceptionType.badResponse,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppValidationException>());
      expect(exception.message, contains('Password'));
    });

    test('handles 500 Internal Server Error', () {
      // Arrange
      final response = Response(
        requestOptions: RequestOptions(path: '/test'),
        statusCode: 500,
      );
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: response,
        type: DioExceptionType.badResponse,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppServerException>());
      expect(exception.message, contains('Server error'));
    });

    test('handles 503 Service Unavailable', () {
      // Arrange
      final response = Response(
        requestOptions: RequestOptions(path: '/test'),
        statusCode: 503,
      );
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        response: response,
        type: DioExceptionType.badResponse,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppServerException>());
      expect((exception as AppServerException).statusCode, 503);
    });

    test('handles request cancelled', () {
      // Arrange
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.cancel,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppNetworkException>());
      expect(exception.message, contains('cancelled'));
    });

    test('handles unknown error', () {
      // Arrange
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.unknown,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppNetworkException>());
    });

    test('handles null response gracefully', () {
      // Arrange
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.badResponse,
      );

      // Act
      final exception = DioErrorHandler.handle(dioException);

      // Assert
      expect(exception, isA<AppServerException>());
    });
  });

  group('Exception Classes Tests', () {
    test('AppNetworkException is throwable', () {
      // Arrange
      final exception = AppNetworkException(message: 'No internet');

      // Assert
      expect(exception, isA<AppException>());
      expect(exception.toString(), 'No internet');
    });

    test('AppServerException stores status code', () {
      // Arrange
      final exception = AppServerException(
        message: 'Server error',
        statusCode: 500,
      );

      // Assert
      expect(exception.statusCode, 500);
    });

    test('AppValidationException stores status code', () {
      // Arrange
      final exception = AppValidationException(
        message: 'Email exists',
        statusCode: 409,
      );

      // Assert
      expect(exception.statusCode, 409);
    });

    test('AppTimeoutException has correct message', () {
      // Arrange
      final exception = AppTimeoutException();

      // Assert
      expect(exception, isA<AppException>());
      expect(exception.message, contains('timeout'));
    });
  });
}
