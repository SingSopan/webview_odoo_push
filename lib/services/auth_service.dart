import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';

class AuthService {
  // Get Odoo session info from local storage
  Future<Map<String, dynamic>> getSessionInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sessionString = prefs.getString(Constants.odooSessionKey);

      if (sessionString == null || sessionString.isEmpty) {
        throw Exception('No session info found');
      }

      return json.decode(sessionString);
    } catch (e) {
      debugPrint('Error getting session info: $e');
      rethrow;
    }
  }

  // Save Odoo session info to local storage
  Future<void> saveSessionInfo(Map<String, dynamic> sessionInfo) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(Constants.odooSessionKey, json.encode(sessionInfo));
    } catch (e) {
      debugPrint('Error saving session info: $e');
      rethrow;
    }
  }

  // Check if user is authenticated
  Future<bool> isAuthenticated() async {
    try {
      final sessionInfo = await getSessionInfo();
      return sessionInfo.containsKey('session_id') &&
          sessionInfo['session_id'] != null &&
          sessionInfo['session_id'].toString().isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  // Logout and clear session
  Future<void> logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(Constants.odooSessionKey);
    } catch (e) {
      debugPrint('Error during logout: $e');
      rethrow;
    }
  }

  // Extract session from WebView cookies
  Future<void> extractSessionFromCookies(String cookies) async {
    try {
      // Parse cookies string
      final Map<String, String> cookieMap = {};
      cookies.split(';').forEach((cookie) {
        final parts = cookie.trim().split('=');
        if (parts.length == 2) {
          cookieMap[parts[0]] = parts[1];
        }
      });

      // Extract session_id
      if (cookieMap.containsKey('session_id')) {
        final sessionInfo = {
          'session_id': cookieMap['session_id'],
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        };
        await saveSessionInfo(sessionInfo);
      }
    } catch (e) {
      debugPrint('Error extracting session from cookies: $e');
      rethrow;
    }
  }
}