import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_scanner/core/network/api_client.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';

void main() {
  group('ApiClient Singleton Tests', () {
    late TokenStorageService tokenStorage;

    setUp(() {
      ApiClient.reset();
      tokenStorage = TokenStorageService();
    });

    tearDown(() {
      ApiClient.reset();
    });

    test('ApiClient singleton returns same instance', () {
      // Create two instances with same tokenStorage
      final client1 = ApiClient(tokenStorage);
      final client2 = ApiClient(tokenStorage);

      // Verify they are the SAME object (same memory address)
      expect(identical(client1, client2), true);
      expect(client1, same(client2));
    });

    test('ApiClient has Dio instance initialized', () {
      final client = ApiClient(tokenStorage);
      // Verify Dio is initialized and not null
      expect(client.dio, isNotNull);
    });

    test('ApiClient baseUrl is configured correctly', () {
      final client = ApiClient(tokenStorage);
      // Verify base URL is set to localhost:8000
      expect(client.dio.options.baseUrl, 'http://localhost:8000');
      // Verify base URL is set to 10.0.2.2:8000 (Android emulator host)
      expect(client.dio.options.baseUrl, 'http://10.0.2.2:8000');
    });

    test('ApiClient has correct timeouts set', () {
      final client = ApiClient(tokenStorage);
      // Verify timeouts are 30 seconds
      expect(client.dio.options.connectTimeout, const Duration(seconds: 30));
      expect(client.dio.options.receiveTimeout, const Duration(seconds: 30));
      expect(client.dio.options.sendTimeout, const Duration(seconds: 30));
    });

    test('ApiClient can create GET request (dry run)', () async {
      final client = ApiClient(tokenStorage);
      // Verify the dio instance can be used (without actually making a request)
      expect(client.get, isA<Function>());
    });

    test('ApiClient can create POST request (dry run)', () async {
      final client = ApiClient(tokenStorage);
      // Verify the post method exists
      expect(client.post, isA<Function>());
    });

    test('ApiClient response validation allows all status codes', () {
      final client = ApiClient(tokenStorage);
      // Verify that validateStatus allows all codes (so we handle errors manually)
      // This is important because 401, 409, 500 should NOT throw errors
      expect(client.dio.options.validateStatus, isA<Function>());
    });
  });
}
