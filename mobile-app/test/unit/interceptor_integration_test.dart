import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_scanner/core/network/api_client.dart';
import 'package:invoice_scanner/core/network/auth_interceptor.dart';
import 'package:invoice_scanner/core/network/token_refresh_interceptor.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';

void main() {
  group('ApiClient Singleton Initialization', () {
    late TokenStorageService tokenStorage;

    setUp(() {
      ApiClient.reset();
      tokenStorage = TokenStorageService();
    });

    tearDown(() {
      ApiClient.reset();
    });

    test('ApiClient is a singleton with parameter-based initialization', () {
      final client1 = ApiClient(tokenStorage);
      final client2 = ApiClient(tokenStorage);
      expect(
        identical(client1, client2),
        true,
        reason: 'Both calls should return the exact same instance',
      );
    });

    test('ApiClient accepts TokenStorageService parameter for DI', () {
      final client = ApiClient(tokenStorage);
      expect(client, isNotNull);
      // Verify Dio is initialized
      expect(client.dio, isNotNull);
    });

    test('reset() clears singleton for testing', () {
      final client1 = ApiClient(tokenStorage);
      ApiClient.reset();
      final client2 = ApiClient(tokenStorage);

      expect(
        identical(client1, client2),
        false,
        reason: 'After reset, new instance should be created',
      );
    });
  });

  group('ApiClient Configuration', () {
    late TokenStorageService tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      ApiClient.reset();
      tokenStorage = TokenStorageService();
      apiClient = ApiClient(tokenStorage);
    });

    tearDown(() {
      ApiClient.reset();
    });

    test('ApiClient configures correct base URL', () {
      expect(
        apiClient.dio.options.baseUrl,
        equals('https://invoicesapp.software'),
      );
    });

    test('ApiClient sets 30 second timeout for all operations', () {
      expect(
        apiClient.dio.options.connectTimeout,
        equals(const Duration(seconds: 30)),
      );
      expect(
        apiClient.dio.options.receiveTimeout,
        equals(const Duration(seconds: 30)),
      );
      expect(
        apiClient.dio.options.sendTimeout,
        equals(const Duration(seconds: 30)),
      );
    });

    test(
      'ApiClient validateStatus accepts all HTTP status codes except 401',
      () {
        final validator = apiClient.dio.options.validateStatus;
        expect(validator, isNotNull);

        expect(validator(200), true, reason: '200 OK should be valid');
        expect(validator(201), true, reason: '201 Created should be valid');
        expect(validator(400), true, reason: '400 Bad Request should be valid');
        expect(
          validator(401),
          false,
          reason: '401 Unauthorized should be treated as an error',
        );
        expect(validator(403), true, reason: '403 Forbidden should be valid');
        expect(validator(404), true, reason: '404 Not Found should be valid');
        expect(
          validator(500),
          true,
          reason: '500 Server Error should be valid',
        );
      },
    );

    test('ApiClient registers both required interceptors', () {
      final interceptors = apiClient.dio.interceptors;

      expect(
        interceptors.whereType<AuthInterceptor>().length,
        greaterThanOrEqualTo(1),
        reason: 'Should have at least one AuthInterceptor',
      );

      expect(
        interceptors.whereType<TokenRefreshInterceptor>().length,
        greaterThanOrEqualTo(1),
        reason: 'Should have at least one TokenRefreshInterceptor',
      );
    });

    test('ApiClient sets JSON content type', () {
      expect(apiClient.dio.options.contentType, equals('application/json'));
    });

    test('ApiClient expects JSON responses', () {
      expect(apiClient.dio.options.responseType, equals(ResponseType.json));
    });
  });

  group('AuthInterceptor Integration', () {
    test('AuthInterceptor is registered in ApiClient', () {
      ApiClient.reset();
      final tokenStorage = TokenStorageService();
      final apiClient = ApiClient(tokenStorage);

      final authInterceptors = apiClient.dio.interceptors
          .whereType<AuthInterceptor>()
          .toList();

      expect(
        authInterceptors.length,
        greaterThanOrEqualTo(1),
        reason: 'AuthInterceptor should be registered',
      );

      ApiClient.reset();
    });

    test('AuthInterceptor class has correct constructor signature', () {
      final tokenStorage = TokenStorageService();
      // Just verify the interceptor can be created
      final authInterceptor = AuthInterceptor(tokenStorage);
      expect(authInterceptor, isNotNull);
    });
  });

  group('TokenRefreshInterceptor Integration', () {
    test('TokenRefreshInterceptor is registered in ApiClient', () {
      ApiClient.reset();
      final tokenStorage = TokenStorageService();
      final apiClient = ApiClient(tokenStorage);

      final refreshInterceptors = apiClient.dio.interceptors
          .whereType<TokenRefreshInterceptor>()
          .toList();

      expect(
        refreshInterceptors.length,
        greaterThanOrEqualTo(1),
        reason: 'TokenRefreshInterceptor should be registered',
      );

      ApiClient.reset();
    });

    test('TokenRefreshInterceptor class has correct constructor signature', () {
      final tokenStorage = TokenStorageService();
      final dio = Dio();
      // Just verify the interceptor can be created
      final refreshInterceptor = TokenRefreshInterceptor(dio, tokenStorage);
      expect(refreshInterceptor, isNotNull);
    });
  });

  group('ApiClient Dependency Injection', () {
    test('ApiClient accepts TokenStorageService for proper DI', () {
      ApiClient.reset();
      final tokenStorage = TokenStorageService();
      final client = ApiClient(tokenStorage);

      expect(client, isNotNull);
      expect(client.dio, isNotNull);

      ApiClient.reset();
    });

    test('ApiClient singleton returns same instance on repeated calls', () {
      ApiClient.reset();
      final tokenStorage = TokenStorageService();

      final instance1 = ApiClient(tokenStorage);
      final instance2 = ApiClient(tokenStorage);

      expect(
        identical(instance1, instance2),
        true,
        reason: 'Should return the same singleton instance',
      );

      ApiClient.reset();
    });

    test('TokenStorageService instance is set during ApiClient creation', () {
      ApiClient.reset();
      final tokenStorage1 = TokenStorageService();
      final client1 = ApiClient(tokenStorage1);

      // Create another client with same storage
      final client2 = ApiClient(tokenStorage1);

      expect(
        identical(client1, client2),
        true,
        reason: 'Both should be the same instance',
      );

      ApiClient.reset();
    });
  });
}
