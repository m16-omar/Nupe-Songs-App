import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConstants {
  // Shared Live Serverpod Backend URL (Alnur Store Serverpod instance)
  static const String liveServerOrigin = 'https://alnur-store.serverpod.space';
  static const String liveBaseUrl = '$liveServerOrigin/api';
  
  // Local Backend fallback URL (Serverpod default webServer is 8082)
  /// Host of a backend running on this machine (the Android emulator reaches
  /// the host machine at 10.0.2.2). `Platform` isn't available on the web.
  static String get localHost => !kIsWeb && Platform.isAndroid ? '10.0.2.2' : '127.0.0.1';
  static String get localBaseUrl => 'http://$localHost:8082/api';
  static String get localServerOrigin => 'http://$localHost:8082';
  
  // Toggle to use live backend or local backend
  static const bool useLiveBackend = true;
  
  // Get active baseUrl & serverOrigin
  static String get baseUrl => useLiveBackend ? liveBaseUrl : localBaseUrl;
  static String get serverOrigin => useLiveBackend ? liveServerOrigin : localServerOrigin;
}
