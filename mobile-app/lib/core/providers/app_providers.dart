import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/network/api_client.dart';
import 'package:invoice_scanner/repositories/auth_repository.dart';
import 'package:invoice_scanner/repositories/invoice_repository.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';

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
