import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_scanner/core/network/response_models.dart';

void main() {
  group('ApiResponse Tests', () {
    test('ApiResponse.fromJson with success status', () {
      // Arrange
      final json = {
        'access_token': 'token123',
        'refresh_token': 'refresh123',
        'user_id': 'user123',
        'email': 'user@example.com',
      };

      // Act
      final response = ApiResponse<TokenResponse>.fromJson(
        json,
        (json) => TokenResponse.fromJson(json),
        statusCode: 200,
      );

      // Assert
      expect(response.isSuccess, true);
      expect(response.statusCode, 200);
      expect(response.data, isNotNull);
      expect(response.data?.accessToken, 'token123');
      expect(response.data?.email, 'user@example.com');
    });

    test('ApiResponse.fromJson with error status', () {
      // Arrange
      final json = {'detail': 'Email already registered'};

      // Act
      final response = ApiResponse<TokenResponse>.fromJson(
        json,
        (json) => TokenResponse.fromJson(json),
        statusCode: 409,
      );

      // Assert
      expect(response.isSuccess, false);
      expect(response.statusCode, 409);
      expect(response.message, 'Email already registered');
      expect(response.data, isNull);
    });

    test('ApiResponse.success factory', () {
      // Arrange
      final tokenResponse = TokenResponse(
        accessToken: 'token',
        refreshToken: 'refresh',
        userId: '123',
        email: 'test@example.com',
      );

      // Act
      final response = ApiResponse<TokenResponse>.success(
        data: tokenResponse,
        statusCode: 200,
        message: 'Login successful',
      );

      // Assert
      expect(response.isSuccess, true);
      expect(response.data, tokenResponse);
      expect(response.message, 'Login successful');
    });

    test('ApiResponse.error factory', () {
      // Act
      final response = ApiResponse<TokenResponse>.error(
        message: 'Authentication failed',
        statusCode: 401,
      );

      // Assert
      expect(response.isSuccess, false);
      expect(response.statusCode, 401);
      expect(response.message, 'Authentication failed');
      expect(response.data, isNull);
    });

    test('ApiResponse detects success for 2xx status codes', () {
      // Test 200
      var response = ApiResponse<String>.fromJson(
        {},
        (json) => 'data',
        statusCode: 200,
      );
      expect(response.isSuccess, true);

      // Test 201
      response = ApiResponse<String>.fromJson(
        {},
        (json) => 'data',
        statusCode: 201,
      );
      expect(response.isSuccess, true);

      // Test 299
      response = ApiResponse<String>.fromJson(
        {},
        (json) => 'data',
        statusCode: 299,
      );
      expect(response.isSuccess, true);
    });

    test('ApiResponse detects failure for non-2xx status codes', () {
      // Test 400
      var response = ApiResponse<String>.fromJson(
        {},
        (json) => 'data',
        statusCode: 400,
      );
      expect(response.isSuccess, false);

      // Test 401
      response = ApiResponse<String>.fromJson(
        {},
        (json) => 'data',
        statusCode: 401,
      );
      expect(response.isSuccess, false);

      // Test 500
      response = ApiResponse<String>.fromJson(
        {},
        (json) => 'data',
        statusCode: 500,
      );
      expect(response.isSuccess, false);
    });

    test('ApiResponse handles null parser gracefully', () {
      // Act
      final response = ApiResponse<TokenResponse>.fromJson(
        {'invalid': 'data'},
        (json) => TokenResponse.fromJson(json),
        statusCode: 200,
      );

      // Assert
      expect(response.statusCode, 200);
      expect(response.data, isNull); // Parser failed, but response still valid
    });
  });

  group('PaginatedResponse Tests', () {
    test('PaginatedResponse.fromJson parses items', () {
      // Arrange
      final json = {
        'items': [
          {'id': 'user1', 'email': 'user1@example.com'},
          {'id': 'user2', 'email': 'user2@example.com'},
        ],
        'total': 42,
        'page': 1,
        'page_size': 10,
      };

      // Act
      final response = PaginatedResponse<UserResponse>.fromJson(
        json,
        (item) => UserResponse.fromJson(item),
      );

      // Assert
      expect(response.items.length, 2);
      expect(response.total, 42);
      expect(response.page, 1);
      expect(response.pageSize, 10);
      expect(response.items[0].id, 'user1');
    });

    test('PaginatedResponse.hasNextPage works correctly', () {
      // Arrange
      final response = PaginatedResponse<String>(
        items: ['1', '2'],
        total: 25,
        page: 1,
        pageSize: 10,
      );

      // Act & Assert
      expect(response.hasNextPage, true);
      expect(response.nextPage, 2);
    });

    test('PaginatedResponse.hasNextPage false for last page', () {
      // Arrange
      final response = PaginatedResponse<String>(
        items: ['1', '2'],
        total: 25,
        page: 3,
        pageSize: 10,
      );

      // Act & Assert
      expect(response.hasNextPage, false);
    });

    test('PaginatedResponse handles alternative field names', () {
      // Backend might use 'data' instead of 'items'
      final json = {
        'data': [
          {'id': 'user1', 'email': 'user1@example.com'},
        ],
        'total': 5,
        'page': 1,
        'pageSize': 10,
      };

      final response = PaginatedResponse<UserResponse>.fromJson(
        json,
        (item) => UserResponse.fromJson(item),
      );

      expect(response.items.length, 1);
      expect(response.items[0].email, 'user1@example.com');
    });
  });

  group('TokenResponse Tests', () {
    test('TokenResponse.fromJson parses correctly', () {
      // Arrange
      final json = {
        'access_token': 'abc123',
        'refresh_token': 'def456',
        'user_id': 'user123',
        'email': 'test@example.com',
      };

      // Act
      final response = TokenResponse.fromJson(json);

      // Assert
      expect(response.accessToken, 'abc123');
      expect(response.refreshToken, 'def456');
      expect(response.userId, 'user123');
      expect(response.email, 'test@example.com');
    });

    test('TokenResponse.toJson serializes correctly', () {
      // Arrange
      final response = TokenResponse(
        accessToken: 'token',
        refreshToken: 'refresh',
        userId: '123',
        email: 'test@example.com',
      );

      // Act
      final json = response.toJson();

      // Assert
      expect(json['access_token'], 'token');
      expect(json['refresh_token'], 'refresh');
      expect(json['user_id'], '123');
      expect(json['email'], 'test@example.com');
    });
  });

  group('UserResponse Tests', () {
    test('UserResponse.fromJson with all fields', () {
      // Arrange
      final json = {
        'id': 'user123',
        'email': 'test@example.com',
        'first_name': 'John',
        'last_name': 'Doe',
      };

      // Act
      final response = UserResponse.fromJson(json);

      // Assert
      expect(response.id, 'user123');
      expect(response.email, 'test@example.com');
      expect(response.firstName, 'John');
      expect(response.lastName, 'Doe');
    });

    test('UserResponse.fromJson with optional fields null', () {
      // Arrange
      final json = {'id': 'user123', 'email': 'test@example.com'};

      // Act
      final response = UserResponse.fromJson(json);

      // Assert
      expect(response.id, 'user123');
      expect(response.email, 'test@example.com');
      expect(response.firstName, isNull);
      expect(response.lastName, isNull);
    });
  });
}
