import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';

void main() {
  late TokenStorageService tokenStorageService;

  setUp(() {
    // Initialize the in-memory mock storage for testing
    FlutterSecureStorage.setMockInitialValues({});
    tokenStorageService = TokenStorageService();
  });

  test('should save and retrieve tokens correctly', () async {
    await tokenStorageService.saveTokens(
      accessToken: 'mock_access_token',
      refreshToken: 'mock_refresh_token',
    );

    final accessToken = await tokenStorageService.getAccessToken();
    final refreshToken = await tokenStorageService.getRefreshToken();

    expect(accessToken, 'mock_access_token');
    expect(refreshToken, 'mock_refresh_token');
  });

  test('hasToken should return true when access token exists', () async {
    await tokenStorageService.saveTokens(
      accessToken: 'mock_access_token',
      refreshToken: 'mock_refresh_token',
    );

    final hasToken = await tokenStorageService.hasToken();
    expect(hasToken, isTrue);
  });

  test('hasToken should return false when no access token exists', () async {
    final hasToken = await tokenStorageService.hasToken();
    expect(hasToken, isFalse);
  });

  test('clearTokens should remove all stored tokens', () async {
    await tokenStorageService.saveTokens(
      accessToken: 'mock_access_token',
      refreshToken: 'mock_refresh_token',
    );

    await tokenStorageService.clearTokens();

    final hasToken = await tokenStorageService.hasToken();
    expect(hasToken, isFalse);
    
    final accessToken = await tokenStorageService.getAccessToken();
    expect(accessToken, isNull);
  });
}
