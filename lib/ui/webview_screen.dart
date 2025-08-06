import 'dart:io';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/auth_service.dart';
import '../services/firebase_messaging_service.dart';
import '../utils/constants.dart';

class OdooWebViewScreen extends StatefulWidget {
  const OdooWebViewScreen({Key? key}) : super(key: key);

  @override
  State<OdooWebViewScreen> createState() => _OdooWebViewScreenState();
}

class _OdooWebViewScreenState extends State<OdooWebViewScreen> {
  late final WebViewController _controller;
  final AuthService _authService = AuthService();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Initialize Firebase messaging service
    FirebaseMessagingService.instance.initialize();

    // Initialize WebView controller
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            setState(() {
              _isLoading = true;
            });
          },
          onPageFinished: (String url) {
            setState(() {
              _isLoading = false;
            });
            _extractCookies();
          },
          onNavigationRequest: (NavigationRequest request) {
            // Handle navigation logic if needed
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(Constants.odooBaseUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_isLoading)
              const Center(
                child: CircularProgressIndicator(),
              ),
          ],
        ),
      ),
    );
  }

  // Extract cookies from WebView to get Odoo session
  Future<void> _extractCookies() async {
    try {
      final cookies = await _controller.runJavaScriptReturningResult(
        'document.cookie',
      );

      // Remove quotes from the JavaScript result
      final cookiesString = cookies.toString().replaceAll('"', '');

      // Extract session from cookies
      await _authService.extractSessionFromCookies(cookiesString);

      // Check if we're authenticated and register token if needed
      final isAuthenticated = await _authService.isAuthenticated();
      if (isAuthenticated) {
        await FirebaseMessagingService.instance.getAndRegisterToken();
      }
    } catch (e) {
      debugPrint('Error extracting cookies: $e');
    }
  }
}