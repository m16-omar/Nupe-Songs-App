import 'dart:io';

class ApiConstants {
  // Shared Live Serverpod Backend URL (Alnur Store Serverpod instance)
  static const String liveServerOrigin = 'https://alnur-store.serverpod.space';
  static const String liveBaseUrl = '$liveServerOrigin/api';
  
  // Local Backend fallback URL (Serverpod default webServer is 8082)
  static String get localBaseUrl => 'http://${Platform.isAndroid ? '10.0.2.2' : '127.0.0.1'}:8082/api';
  static String get localServerOrigin => 'http://${Platform.isAndroid ? '10.0.2.2' : '127.0.0.1'}:8082';
  
  // Toggle to use live backend or local backend
  static const bool useLiveBackend = true;
  
  // Get active baseUrl & serverOrigin
  static String get baseUrl => useLiveBackend ? liveBaseUrl : localBaseUrl;
  static String get serverOrigin => useLiveBackend ? liveServerOrigin : localServerOrigin;
}
