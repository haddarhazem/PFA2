import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invoice_scanner/core/network/api_client.dart';
import 'package:invoice_scanner/repositories/auth_repository.dart';
import 'package:invoice_scanner/services/token_storage_service.dart';

/// Simple provider to verify Riverpod is working
final appNameProvider = Provider<String>((ref) {
  return 'PFA2 - Invoice Scanner';
});

/// Token storage provider — single instance across the app
final tokenStorageProvider = Provider<TokenStorageService>((ref) {
  return TokenStorageService();
});

/// Auth Repository provider
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final tokenStorage = ref.read(tokenStorageProvider);
  return AuthRepository(ApiClient(), tokenStorage);
});
