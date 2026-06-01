// lib/services/notification_service.dart
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ✅ This must be a top-level function (outside the class) so it can run 
// even when the app is completely closed or running in the background.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint("Handling a background message: ${message.messageId}");
  // You can add logic here later if you want the app to do something specific
  // when a notification arrives while the app is closed.
}

class NotificationService {
  static final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  static final _supabase = Supabase.instance.client;

  // ✅ Call this once when the user logs in / the home screen loads
  static Future<void> initialize(String userId) async {
    try {
      // 1. Listen for background messages
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      // 2. Request permissions (Triggers the native iOS/Android popup)
      NotificationSettings settings = await _fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('User granted push notification permissions');
        
        // 3. Get the unique FCM token for this specific device
        String? token = await _fcm.getToken();
        debugPrint('FCM Token: $token');

        // ✅ NEW: Subscribe to the daily motivation broadcast!
        // Anyone subscribed to this topic will receive the morning mass-blast.
        await _fcm.subscribeToTopic('daily_motivation');
        debugPrint('✅ Subscribed to daily_motivation topic');

        // 4. Save the token to Supabase
        if (token != null && userId.isNotEmpty) {
          await _saveTokenToSupabase(userId, token);
        }

        // 5. Listen for token refreshes (Firebase occasionally cycles these for security)
        _fcm.onTokenRefresh.listen((newToken) {
          _saveTokenToSupabase(userId, newToken);
        });

        // 6. Handle messages that arrive while the app is currently OPEN and on-screen
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          debugPrint('Got a message whilst in the foreground!');
          if (message.notification != null) {
            debugPrint('Message Title: ${message.notification?.title}');
            debugPrint('Message Body: ${message.notification?.body}');
            // Note: Firebase doesn't show standard drop-down banners if the app is open.
            // If you want a banner to show while they are using the app, you would 
            // trigger a local Snackbar or dialog right here.
          }
        });
      } else {
        debugPrint('User declined push notification permissions');
      }
    } catch (e) {
      debugPrint('Failed to initialize notifications: $e');
    }
  }

  // ✅ Helper to write the token to your users table
  static Future<void> _saveTokenToSupabase(String userId, String token) async {
    try {
      await _supabase.from('users').update({
        'fcm_token': token,
      }).eq('id', userId);
      debugPrint('✅ Successfully saved FCM token to Supabase users table');
    } catch (e) {
      debugPrint('❌ Error saving FCM token to Supabase: $e');
    }
  }
}