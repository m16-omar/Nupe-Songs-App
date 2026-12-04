import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// Holds the signed-in listener's access token so every request to the
/// Nupe Songs backend can be attributed to that listener.
///
/// The backend uses the bearer token on any `/api/**` call to keep the
/// listener's "online" status and last activity fresh for the admin dashboard.
class ApiSession {
  ApiSession._();

  static String? accessToken;

  /// Short platform label stored on the listener record (max 30 chars).
  static String get platform {
    if (kIsWeb) return 'Web';
    if (Platform.isIOS) return 'iOS';
    if (Platform.isAndroid) return 'Android';
    return Platform.operatingSystem;
  }

  /// JSON headers, plus `Authorization` when a listener is signed in.
  static Map<String, String> headers({Map<String, String>? extra}) {
    final token = accessToken;
    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      ...?extra,
    };
  }
}
