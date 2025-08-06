import 'dart:convert';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';
import 'odoo_token_service.dart';

class FirebaseMessagingService {
  static FirebaseMessagingService? _instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final OdooTokenService _odooTokenService = OdooTokenService();
  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
  FlutterLocalNotificationsPlugin();

  // Private constructor
  FirebaseMessagingService._();

  // Singleton pattern
  static FirebaseMessagingService get instance {
    _instance ??= FirebaseMessagingService._();
    return _instance!;
  }

  // Initialize Firebase and notification settings
  Future<void> initialize() async {
    // Initialize Firebase
    await Firebase.initializeApp();

    // Initialize local notifications
    const AndroidInitializationSettings initializationSettingsAndroid =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    final DarwinInitializationSettings initializationSettingsIOS =
    DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    final InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await _flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Request permission (iOS)
    if (Platform.isIOS) {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    // Get and register token
    await getAndRegisterToken();

    // Listen for token refresh
    _messaging.onTokenRefresh.listen(_handleTokenRefresh);

    // Set up message handlers
    _setupMessageHandlers();
  }

  // Get and register FCM token with Odoo
  Future<void> getAndRegisterToken() async {
    try {
      String? token = await _messaging.getToken();
      if (token != null) {
        await _saveTokenLocally(token);
        await _registerTokenWithOdoo(token);
      }
    } catch (e) {
      debugPrint('Error getting/registering FCM token: $e');
    }
  }

  // Handle token refresh
  Future<void> _handleTokenRefresh(String newToken) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? oldToken = prefs.getString(Constants.fcmTokenKey);

      // Save new token locally
      await _saveTokenLocally(newToken);

      // If old token exists, update it in Odoo, otherwise register new token
      if (oldToken != null && oldToken.isNotEmpty) {
        await _odooTokenService.updateToken(oldToken, newToken);
      } else {
        await _registerTokenWithOdoo(newToken);
      }
    } catch (e) {
      debugPrint('Error handling token refresh: $e');
    }
  }

  // Save token to shared preferences
  Future<void> _saveTokenLocally(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(Constants.fcmTokenKey, token);
  }

  // Register token with Odoo
  Future<void> _registerTokenWithOdoo(String token) async {
    try {
      final response = await _odooTokenService.registerToken(token);
      debugPrint('Token registered with Odoo: ${response.toString()}');
    } catch (e) {
      debugPrint('Error registering token with Odoo: $e');
    }
  }

  // Set up message handlers for different app states
  void _setupMessageHandlers() {
    // Foreground message handler
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Background message handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Notification opened app from terminated state
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) {
        _handleNotificationOpenedApp(message);
      }
    });

    // Notification opened app from background state
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationOpenedApp);
  }

  // Handle foreground message
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    debugPrint('Handling foreground message: ${message.messageId}');
    _showLocalNotification(message);
  }

  // Show local notification for foreground messages
  Future<void> _showLocalNotification(RemoteMessage message) async {
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;

    if (notification != null) {
      await _flutterLocalNotificationsPlugin.show(
        notification.hashCode,
        notification.title,
        notification.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'odoo_channel_id',
            'Odoo Notifications',
            channelDescription: 'Channel for Odoo notifications',
            importance: Importance.max,
            priority: Priority.high,
            icon: android?.smallIcon,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: json.encode(message.data),
      );
    }
  }

  // Handle notification tap
  void _onNotificationTapped(NotificationResponse response) {
    if (response.payload != null) {
      try {
        final data = json.decode(response.payload!);
        // Process notification data and navigate as needed
        debugPrint('Notification tapped with data: $data');
        // TODO: Implement navigation or other action based on notification data
      } catch (e) {
        debugPrint('Error processing notification payload: $e');
      }
    }
  }

  // Handle notification opened app from background/terminated state
  void _handleNotificationOpenedApp(RemoteMessage message) {
    debugPrint('Notification opened app: ${message.messageId}');
    // TODO: Implement navigation or other action based on notification data
  }
}

// Top-level function for handling background messages
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Need to initialize Firebase here as well for background handling
  await Firebase.initializeApp();
  debugPrint('Handling background message: ${message.messageId}');
}