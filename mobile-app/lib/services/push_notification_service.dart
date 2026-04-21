import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:invoice_scanner/core/providers/app_providers.dart';
import 'package:invoice_scanner/controllers/invoice_list_controller.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint("Handling a background message: ${message.messageId}");
}

final pushNotificationServiceProvider = Provider<PushNotificationService>((
  ref,
) {
  return PushNotificationService(ref);
});

class PushNotificationService {
  final Ref _ref;

  PushNotificationService(this._ref);

  Future<void> init() async {
    // 1. Request notification permissions from the user
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // 2. Get the unique FCM device token
    final fcmToken = await FirebaseMessaging.instance.getToken();
    if (fcmToken != null) {
      debugPrint("📱 FCM Token: $fcmToken");
      // Send this token to your backend so it knows where to send updates
      try {
        final apiClient = _ref.read(apiClientProvider);
        await apiClient.dio.patch(
          '/api/v1/auth/me/fcm-token',
          data: {'fcm_token': fcmToken},
        );
        debugPrint("✅ FCM Token registered with backend.");
      } catch (e) {
        debugPrint("❌ Failed to register FCM token: $e");
      }
    }

    // 3. Listen for messages while the app is open (Foreground)
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('🔔 Got a foreground message! Data: ${message.data}');

      if (message.data['type'] == 'invoice_update') {
        debugPrint('✅ Invoice extraction finished! Triggering UI refresh...');
        _ref.read(invoiceListControllerProvider.notifier).refresh();
      }
    });

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  }
}
