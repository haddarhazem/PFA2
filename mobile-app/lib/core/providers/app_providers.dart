import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/network/api_client.dart';
import 'package:invoice_scanner/controllers/session_expiry_controller.dart';
import 'package:invoice_scanner/repositories/auth_repository.dart';
import 'package:invoice_scanner/repositories/invoice_repository.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';
import 'package:invoice_scanner/services/file_upload_service.dart';

/// Simple provider to verify Riverpod is working
final appNameProvider = Provider<String>((ref) {
  return 'PFA2 - Invoice Scanner';
});

/// Token storage provider — single instance across the app
/// This ensures all parts of the app (interceptors, repositories, etc.)
/// use the SAME TokenStorageService instance for consistency
final tokenStorageProvider = Provider<TokenStorageService>((ref) {
  return TokenStorageService();
});

/// API Client provider with proper dependency injection
/// The ApiClient receives the TokenStorageService from the provider above
/// This ensures:
/// 1. Single instance of ApiClient (singleton)
/// 2. Single instance of TokenStorageService (via provider)
/// 3. Interceptors use the same TokenStorageService instance
/// 4. Easy to test with mocked providers
final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStorage = ref.watch(tokenStorageProvider);
  return ApiClient(tokenStorage);
});

/// Auth Repository provider
/// Depends on apiClientProvider and tokenStorageProvider
/// This means when they change, authRepositoryProvider is invalidated too
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final tokenStorage = ref.watch(tokenStorageProvider);
  return AuthRepository(apiClient, tokenStorage);
});

/// Invoice Repository provider
/// Depends on apiClientProvider
final invoiceRepositoryProvider = Provider<InvoiceRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return InvoiceRepository(apiClient);
});

/// File Upload Service provider
/// Centralizes file picking, cropping, and validation logic
final fileUploadServiceProvider = Provider<FileUploadService>((ref) {
  return FileUploadService();
});

/// Initialization provider - sets up session expiry callback
/// This should be watched in main.dart to ensure the callback is registered
final appInitializationProvider = FutureProvider<void>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final sessionExpiryNotifier = ref.watch(sessionExpiryProvider.notifier);

  // Set up the session expiry callback so the interceptor can notify the app
  // when token refresh fails permanently
  apiClient.setOnSessionExpiry(() {
    sessionExpiryNotifier.handleUnrecoverable401();
  });
});
