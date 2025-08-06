import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:provider/provider.dart';
import 'dart:convert';

import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../services/firebase_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/loading_widget.dart';
import 'login_screen.dart';

class OdooWebViewScreen extends StatefulWidget {
  @override
  _OdooWebViewScreenState createState() => _OdooWebViewScreenState();
}

class _OdooWebViewScreenState extends State<OdooWebViewScreen> {
  late WebViewController _controller;
  bool _isLoading = true;
  bool _isLoggedIn = false;
  String _currentUrl = AppConstants.ODOO_LOGIN_URL;
  late FirebaseService _firebaseService;

  @override
  void initState() {
    super.initState();
    _firebaseService = Provider.of<FirebaseService>(context, listen: false);
    _initializeWebView();
    _setupFirebaseMessaging();
  }

  void _initializeWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent('Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.120 Mobile Safari/537.36 OdooMobile/1.0')
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            setState(() {
              _isLoading = true;
              _currentUrl = url;
            });
          },
          onPageFinished: (String url) async {
            setState(() {
              _isLoading = false;
              _currentUrl = url;
            });
            await _handlePageFinished(url);
          },
          onWebResourceError: (WebResourceError error) {
            print('WebView error: ${error.description}');
            Helpers.showSnackBar(
              context,
              'Connection error: ${error.description}',
              isError: true,
            );
          },
        ),
      )
      ..loadRequest(Uri.parse(AppConstants.ODOO_LOGIN_URL));
  }

  void _setupFirebaseMessaging() {
    // Listen to foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('Received foreground message: ${message.notification?.title}');
      NotificationService.showNotificationFromMessage(message);
    });

    // Handle notification taps when app is in background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('Notification opened app: ${message.data}');
      _handleNotificationTap(message);
    });

    // Check for initial message when app is opened from terminated state
    FirebaseMessaging.instance.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        print('App opened from notification: ${message.data}');
        _handleNotificationTap(message);
      }
    });
  }

  Future<void> _handlePageFinished(String url) async {
    print('Page finished loading: $url');

    // Check if user is on dashboard (logged in)
    if (url.contains('/web') && !url.contains('/login')) {
      if (!_isLoggedIn) {
        setState(() {
          _isLoggedIn = true;
        });
        await StorageService.setUserLoggedIn(true);
        await _registerFirebaseToken();

        Helpers.showSnackBar(context, 'Successfully logged in to Odoo!');
      }
    }

    // Extract and store session cookies
    await _extractSessionCookies();

    // Inject JavaScript for better mobile experience
    await _injectMobileOptimizations();
  }

  Future<void> _extractSessionCookies() async {
    try {
      final String cookieScript = '''
        document.cookie.split(';').reduce((cookies, cookie) => {
          const [name, value] = cookie.trim().split('=');
          cookies[name] = value;
          return cookies;
        }, {});
      ''';

      final result = await _controller.runJavaScriptReturningResult(cookieScript);
      if (result != null) {
        final String resultString = result.toString();
        if (resultString != 'null' && resultString.isNotEmpty) {
          try {
            final Map<String, dynamic> cookies = jsonDecode(resultString);
            final Map<String, String> sessionCookies = cookies.map(
                  (key, value) => MapEntry(key, value?.toString() ?? ''),
            );
            await StorageService.setSessionCookies(sessionCookies);
          } catch (e) {
            print('Error parsing cookies: $e');
          }
        }
      }
    } catch (e) {
      print('Error extracting cookies: $e');
    }
  }

  Future<void> _injectMobileOptimizations() async {
    const String mobileScript = '''
      // Improve mobile touch experience
      document.body.style.touchAction = 'manipulation';
      
      // Add meta viewport if not exists
      if (!document.querySelector('meta[name="viewport"]')) {
        var meta = document.createElement('meta');
        meta.name = 'viewport';
        meta.content = 'width=device-width, initial-scale=1.0, user-scalable=no';
        document.head.appendChild(meta);
      }
      
      // Hide elements that might interfere with mobile experience
      var elementsToHide = document.querySelectorAll('.o_main_navbar .o_debug_manager');
      elementsToHide.forEach(function(el) {
        el.style.display = 'none';
      });
    ''';

    try {
      await _controller.runJavaScript(mobileScript);
    } catch (e) {
      print('Error injecting mobile optimizations: $e');
    }
  }

  Future<void> _registerFirebaseToken() async {
    try {
      final String? token = await _firebaseService.getToken();
      if (token != null) {
        final bool success = await _firebaseService.registerTokenToOdoo(token);
        if (success) {
          print('Firebase token registered successfully');
        } else {
          print('Failed to register Firebase token');
        }
      }
    } catch (e) {
      print('Error registering Firebase token: $e');
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    final String? url = message.data['url'];
    if (url != null && Helpers.isValidUrl(url)) {
      _controller.loadRequest(Uri.parse(url));
    }
  }

  Future<void> _refreshPage() async {
    await _controller.reload();
  }

  Future<void> _goBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
    }
  }

  Future<void> _goForward() async {
    if (await _controller.canGoForward()) {
      await _controller.goForward();
    }
  }

  void _logout() async {
    await StorageService.clearAllData();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => LoginScreen()),
    );
  }

  void _showMenu() {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Container(
          padding: EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.refresh),
                title: Text('Refresh'),
                onTap: () {
                  Navigator.pop(context);
                  _refreshPage();
                },
              ),
              ListTile(
                leading: Icon(Icons.home),
                title: Text('Home'),
                onTap: () {
                  Navigator.pop(context);
                  _controller.loadRequest(Uri.parse('${AppConstants.ODOO_BASE_URL}/web'));
                },
              ),
              ListTile(
                leading: Icon(Icons.notifications),
                title: Text('Notifications'),
                onTap: () {
                  Navigator.pop(context);
                  _controller.loadRequest(Uri.parse('${AppConstants.ODOO_BASE_URL}/web#action=mail.action_discuss'));
                },
              ),
              Divider(),
              ListTile(
                leading: Icon(Icons.logout, color: Colors.red),
                title: Text('Logout', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _logout();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: 'Odoo Mobile',
        isLoggedIn: _isLoggedIn,
        currentUrl: _currentUrl,
        onBack: _goBack,
        onForward: _goForward,
        onRefresh: _refreshPage,
        onMenu: _showMenu,
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading) LoadingWidget(),
        ],
      ),
    );
  }
}