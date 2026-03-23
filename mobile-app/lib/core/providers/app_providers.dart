import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Simple provider to verify Riverpod is working
final appNameProvider = Provider<String>((ref) {
  return 'PFA2 - Invoice Scanner';
});
