import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';
import 'auth_service.dart';

class OdooTokenService {
  final AuthService _authService = AuthService();

  // Register a new token with Odoo
  Future<Map<String, dynamic>> registerToken(String token) async {
    try {
      final String os = Platform.isAndroid ? 'android' : 'ios';
      final url = Uri.parse('${Constants.odooBaseUrl}/mobile/token/register');

      final Map<String, dynamic> requestBody = {
        'token': token,
        'os': os,
      };

      final response = await http.post(
        url,
        headers: await _getHeaders(),
        body: json.encode(requestBody),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw Exception('Failed to register token: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error registering token: $e');
      rethrow;
    }
  }

  // Update an existing token in Odoo
  Future<Map<String, dynamic>> updateToken(String oldToken, String newToken) async {
    try {
      final String os = Platform.isAndroid ? 'android' : 'ios';
      final url = Uri.parse('${Constants.odooBaseUrl}/mobile/token/update');

      final Map<String, dynamic> requestBody = {
        'old_token': oldToken,
        'new_token': newToken,
        'os': os,
      };

      final response = await http.post(
        url,
        headers: await _getHeaders(),
        body: json.encode(requestBody),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw Exception('Failed to update token: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error updating token: $e');
      rethrow;
    }
  }

  // Get token info from Odoo
  Future<Map<String, dynamic>> getTokenInfo() async {
    try {
      final url = Uri.parse('${Constants.odooBaseUrl}/mobile/token/info');

      final response = await http.get(
        url,
        headers: await _getHeaders(),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw Exception('Failed to get token info: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error getting token info: $e');
      rethrow;
    }
  }

  // Get headers with authentication
  Future<Map<String, String>> _getHeaders() async {
    // Get session info from AuthService
    final sessionInfo = await _authService.getSessionInfo();

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Cookie': 'session_id=${sessionInfo['session_id']}',
    };
  }
}