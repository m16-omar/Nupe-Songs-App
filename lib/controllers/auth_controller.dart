import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/constants/api_constants.dart';
import '../core/network/api_session.dart';
import '../services/storage_service.dart';

class AuthController extends ChangeNotifier {
  /// The backend marks a listener "online" if seen within 5 minutes, so a
  /// heartbeat every 2 minutes keeps them online while the app is open.
  static const Duration _heartbeatInterval = Duration(minutes: 2);

  bool _isAuthenticated = false;
  bool _isGuest = false;
  bool _isLoading = false;
  bool _isStaff = false;
  String? _userName;
  String? _userEmail;
  String? _token;
  String? _refreshToken;
  Timer? _heartbeatTimer;

  final StorageService _storage = StorageService();
  bool _isStorageInitialized = false;

  bool get isAuthenticated => _isAuthenticated;
  bool get isGuest => _isGuest;
  bool get isLoading => _isLoading;
  bool get isStaff => _isStaff;
  String? get userName => _userName;
  String? get userEmail => _userEmail;
  String? get token => _token;
  String? get refreshToken => _refreshToken;

  int _activePort = 8082;

  String get baseUrl => ApiConstants.baseUrl;

  Future<void> _ensureStorage() async {
    if (!_isStorageInitialized) {
      await _storage.init();
      _isStorageInitialized = true;
    }
  }

  void _setAccessToken(String? token) {
    _token = token;
    ApiSession.accessToken = token;
  }

  Future<http.Response> _sendRequest(
    String method,
    String path, {
    Map<String, String>? headers,
    Object? body,
  }) async {
    final mergedHeaders = {
      'Content-Type': 'application/json',
      ...?headers,
    };

    if (ApiConstants.useLiveBackend) {
      final uri = Uri.parse('${ApiConstants.baseUrl}$path');
      const timeoutDuration = Duration(seconds: 30);
      try {
        final http.Response response;
        if (method == 'POST') {
          response = await http
              .post(uri, headers: mergedHeaders, body: body)
              .timeout(timeoutDuration);
        } else if (method == 'GET') {
          response = await http
              .get(uri, headers: mergedHeaders)
              .timeout(timeoutDuration);
        } else {
          throw UnsupportedError('Unsupported HTTP method: $method');
        }
        return response;
      } catch (e) {
        if (kDebugMode) {
          print('Request error to live backend path $path: $e');
        }
        rethrow;
      }
    }

    final ports = [8082, 8000];

    // Prioritize currently active port
    ports.remove(_activePort);
    ports.insert(0, _activePort);

    dynamic lastException;

    for (final port in ports) {
      final host = Platform.isAndroid ? '10.0.2.2' : '127.0.0.1';
      final uri = Uri.parse('http://$host:$port/api$path');

      try {
        final http.Response response;

        if (method == 'POST') {
          response = await http
              .post(uri, headers: mergedHeaders, body: body)
              .timeout(const Duration(seconds: 4));
        } else if (method == 'GET') {
          response = await http
              .get(uri, headers: mergedHeaders)
              .timeout(const Duration(seconds: 4));
        } else {
          throw UnsupportedError('Unsupported HTTP method: $method');
        }

        // Request succeeded, remember this port
        _activePort = port;
        return response;
      } on SocketException catch (e) {
        lastException = e;
        if (kDebugMode) {
          print('Connection refused on port $port for path $path. Trying next candidate...');
        }
      } catch (e) {
        lastException = e;
        if (kDebugMode) {
          print('Request error on port $port for path $path: $e. Trying next candidate...');
        }
      }
    }

    throw lastException ?? Exception('Connection failed to all host candidates');
  }

  // ---------------------------------------------------------------------------
  // Session helpers
  // ---------------------------------------------------------------------------

  /// Applies a listener profile (`/auth/me` or the `user` field of a
  /// login/register response) and persists the session.
  Future<void> _applyProfile(Map<String, dynamic> profile) async {
    _isAuthenticated = true;
    _isGuest = false;
    _isStaff = profile['is_staff'] as bool? ?? false;
    final fullName = (profile['full_name'] as String?)?.trim();
    final composed = '${profile['first_name'] ?? ''} ${profile['last_name'] ?? ''}'.trim();
    _userName = (fullName != null && fullName.isNotEmpty)
        ? fullName
        : (composed.isNotEmpty ? composed : profile['username'] as String?);
    _userEmail = profile['email'] as String?;

    await _storage.setString('auth_username', _userName ?? '');
    await _storage.setString('auth_email', _userEmail ?? '');
    await _storage.setBool('auth_is_authenticated', true);
    await _storage.setBool('auth_is_guest', false);
    await _storage.setBool('auth_is_staff', _isStaff);
  }

  /// Stores the tokens and profile from a login or register response.
  Future<(bool, String?)> _completeAuth(Map<String, dynamic> data) async {
    final accessToken = data['access'] as String?;
    final refreshToken = data['refresh'] as String?;
    if (accessToken == null || refreshToken == null) {
      return (false, 'Unexpected response from server. Please try again.');
    }

    _setAccessToken(accessToken);
    _refreshToken = refreshToken;
    await _storage.setString('auth_token', accessToken);
    await _storage.setString('auth_refresh_token', refreshToken);

    var profile = data['user'];
    if (profile is! Map<String, dynamic>) {
      final meResponse = await _sendRequest('GET', '/auth/me', headers: ApiSession.headers());
      if (meResponse.statusCode != 200) {
        return (false, _parseErrorBody(meResponse));
      }
      profile = json.decode(meResponse.body) as Map<String, dynamic>;
    }
    await _applyProfile(profile);
    _startHeartbeat();
    return (true, null);
  }

  Future<bool> _fetchProfile() async {
    final response = await _sendRequest('GET', '/auth/me', headers: ApiSession.headers());
    if (response.statusCode != 200) return false;
    await _applyProfile(json.decode(response.body) as Map<String, dynamic>);
    return true;
  }

  // ---------------------------------------------------------------------------
  // Presence heartbeat (drives "online" + last activity in the admin dashboard)
  // ---------------------------------------------------------------------------

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    sendHeartbeat();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) => sendHeartbeat());
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  /// Tells the backend this listener is active. Safe to call any time; it
  /// does nothing for guests and never throws.
  Future<void> sendHeartbeat({String? activity}) async {
    if (!_isAuthenticated || _token == null) return;
    final body = json.encode({
      'platform': ApiSession.platform,
      if (activity != null) 'activity': activity,
    });
    try {
      var response = await _sendRequest('POST', '/auth/heartbeat',
          headers: ApiSession.headers(), body: body);
      if (response.statusCode == 401 && await _refreshAccessToken()) {
        response = await _sendRequest('POST', '/auth/heartbeat',
            headers: ApiSession.headers(), body: body);
      }
      if (kDebugMode && response.statusCode != 200) {
        print('Heartbeat failed with status ${response.statusCode}');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Heartbeat error: $e');
      }
    }
  }

  /// Asks Nupe Studio to add a song. Returns whether it was sent and a message
  /// for the listener.
  Future<(bool, String)> requestSong({
    required String title,
    String artist = '',
    String note = '',
  }) async {
    if (!_isAuthenticated) return (false, 'Sign in to request a song');
    final body = json.encode({
      'title': title.trim(),
      'artist': artist.trim(),
      'note': note.trim(),
    });
    Future<http.Response> send() =>
        _sendRequest('POST', '/song-requests', headers: ApiSession.headers(), body: body);
    try {
      var response = await send();
      if (response.statusCode == 401 && await _refreshAccessToken()) {
        response = await send();
      }
      switch (response.statusCode) {
        case 201:
          return (true, 'Thanks! Your song request was sent');
        case 200:
          return (true, "You've already requested this song");
        case 401:
          return (false, 'Your session has expired. Sign in again to request a song.');
        case 429:
          return (false, "You've sent several requests. Please try again later.");
        default:
          return (false, _parseErrorBody(response));
      }
    } catch (_) {
      return (false, "Your request couldn't be sent. Check your connection and try again.");
    }
  }

  // ---------------------------------------------------------------------------
  // Public auth API
  // ---------------------------------------------------------------------------

  Future<void> tryAutoLogin() async {
    await _ensureStorage();

    final wasGuest = _storage.getBool('auth_is_guest', defaultValue: false);
    if (wasGuest) {
      _isGuest = true;
      _isAuthenticated = false;
      notifyListeners();
      return;
    }

    final savedToken = _storage.getString('auth_token');
    final savedRefreshToken = _storage.getString('auth_refresh_token');

    if (savedToken == null && savedRefreshToken == null) {
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      _setAccessToken(savedToken);
      _refreshToken = savedRefreshToken;

      var authenticated = savedToken != null && await _fetchProfile();

      // Access token missing or expired: try the refresh token.
      if (!authenticated && savedRefreshToken != null && await _refreshAccessToken()) {
        authenticated = await _fetchProfile();
      }

      if (authenticated) {
        if (kDebugMode) {
          print('tryAutoLogin: restored session for $_userName');
        }
        _startHeartbeat();
        return;
      }

      if (kDebugMode) {
        print('tryAutoLogin: tokens are invalid or expired');
      }
      await _clearSession();
    } catch (e) {
      if (kDebugMode) {
        print('Auto-login network request failed: $e');
      }

      // Offline: keep the cached session so downloaded music stays usable.
      final wasAuthed = _storage.getBool('auth_is_authenticated', defaultValue: false);
      if (wasAuthed) {
        _setAccessToken(savedToken);
        _refreshToken = savedRefreshToken;
        _isAuthenticated = true;
        _isGuest = false;
        _isStaff = _storage.getBool('auth_is_staff', defaultValue: false);
        _userName = _storage.getString('auth_username') ?? 'User';
        _userEmail = _storage.getString('auth_email');
        _startHeartbeat();
      } else {
        await _clearSession();
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> _refreshAccessToken() async {
    await _ensureStorage();
    final savedRefreshToken = _refreshToken ?? _storage.getString('auth_refresh_token');
    if (savedRefreshToken == null) return false;

    try {
      final response = await _sendRequest(
        'POST',
        '/auth/token/refresh',
        body: json.encode({'refresh': savedRefreshToken}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final accessToken = data['access'] as String;
        final newRefreshToken = data['refresh'] as String?;

        _setAccessToken(accessToken);
        await _storage.setString('auth_token', accessToken);

        if (newRefreshToken != null) {
          _refreshToken = newRefreshToken;
          await _storage.setString('auth_refresh_token', newRefreshToken);
        }
        return true;
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error during token refresh: $e');
      }
    }
    return false;
  }

  /// Signs in with an email address or a username.
  Future<(bool, String?)> login(String usernameOrEmail, String password) async {
    _isLoading = true;
    notifyListeners();
    await _ensureStorage();

    final identifier = usernameOrEmail.trim().toLowerCase();
    final isEmail = identifier.contains('@');

    try {
      final response = await _sendRequest(
        'POST',
        '/auth/login',
        body: json.encode({
          isEmail ? 'email' : 'username': identifier,
          'password': password,
          'platform': ApiSession.platform,
        }),
      );

      if (response.statusCode == 200) {
        return await _completeAuth(json.decode(response.body) as Map<String, dynamic>);
      }
      return (false, _parseErrorBody(response));
    } catch (e) {
      if (kDebugMode) {
        print('Login execution error: $e');
      }
      return (false, 'Network connection failed. Please make sure the server is reachable.');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Creates a listener account. The backend requires a username, so one is
  /// derived from the email address (retrying with a suffix if it is taken).
  Future<(bool, String?)> signup(String firstName, String email, String password) async {
    _isLoading = true;
    notifyListeners();
    await _ensureStorage();

    final normalizedEmail = email.trim().toLowerCase();

    try {
      var username = _usernameFromEmail(normalizedEmail);
      for (var attempt = 0; attempt < 3; attempt++) {
        final response = await _sendRequest(
          'POST',
          '/auth/register',
          body: json.encode({
            'username': username,
            'email': normalizedEmail,
            'password': password,
            'first_name': firstName.trim(),
            'platform': ApiSession.platform,
          }),
        );

        if (response.statusCode == 201) {
          return await _completeAuth(json.decode(response.body) as Map<String, dynamic>);
        }

        // Only the generated username clashed: try another one.
        final body = _tryDecodeMap(response.body);
        final usernameTaken = response.statusCode == 400 &&
            body != null &&
            body.containsKey('username') &&
            !body.containsKey('email') &&
            !body.containsKey('password');
        if (!usernameTaken) {
          return (false, _parseErrorBody(response));
        }
        username = _usernameFromEmail(normalizedEmail, withSuffix: true);
      }
      return (false, 'Could not create a unique username. Please try again.');
    } catch (e) {
      if (kDebugMode) {
        print('Registration request failed: $e');
      }
      return (false, 'Network connection failed. Please make sure the server is reachable.');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void continueAsGuest() async {
    _stopHeartbeat();
    _isAuthenticated = false;
    _isGuest = true;
    _userName = null;
    _userEmail = null;
    _setAccessToken(null);
    _refreshToken = null;
    await _ensureStorage();
    await _storage.setBool('auth_is_guest', true);
    await _storage.remove('auth_token');
    await _storage.remove('auth_refresh_token');
    await _storage.remove('auth_username');
    await _storage.remove('auth_email');
    await _storage.setBool('auth_is_authenticated', false);
    notifyListeners();
  }

  void logout() async {
    await _ensureStorage();
    // Let the backend mark the listener as signed out (best effort).
    if (_token != null) {
      final headers = ApiSession.headers();
      unawaited(
        _sendRequest('POST', '/auth/logout', headers: headers).then((_) {}, onError: (_) {}),
      );
    }
    await _clearSession();
    notifyListeners();
  }

  Future<void> _clearSession() async {
    _stopHeartbeat();
    _setAccessToken(null);
    _refreshToken = null;
    _isAuthenticated = false;
    _isGuest = false;
    _isStaff = false;
    _userName = null;
    _userEmail = null;
    await _storage.remove('auth_token');
    await _storage.remove('auth_refresh_token');
    await _storage.remove('auth_username');
    await _storage.remove('auth_email');
    await _storage.remove('auth_is_guest');
    await _storage.remove('auth_is_authenticated');
    await _storage.remove('auth_is_staff');
  }

  Future<(bool, String?)> sendPasswordResetEmail(String email) async {
    _isLoading = true;
    notifyListeners();

    // Simulated: the backend does not expose a password reset route yet.
    await Future.delayed(const Duration(milliseconds: 1500));

    if (email.trim().isEmpty || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
      _isLoading = false;
      notifyListeners();
      return (false, 'Please enter a valid email address.');
    }

    _isLoading = false;
    notifyListeners();
    return (true, null);
  }

  @override
  void dispose() {
    _stopHeartbeat();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Utilities
  // ---------------------------------------------------------------------------

  /// Builds a username matching the backend rule `^[a-z0-9_.]{3,30}$`.
  static String _usernameFromEmail(String email, {bool withSuffix = false}) {
    var base = email.split('@').first.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_.]'), '');
    if (base.length < 3) base = 'nupe$base';
    if (withSuffix) {
      final suffix = (1000 + Random().nextInt(9000)).toString();
      if (base.length > 25) base = base.substring(0, 25);
      return '${base}_$suffix';
    }
    return base.length > 30 ? base.substring(0, 30) : base;
  }

  static Map<String, dynamic>? _tryDecodeMap(String body) {
    try {
      final decoded = json.decode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  String _parseErrorBody(http.Response response) {
    final body = _tryDecodeMap(response.body);
    if (body == null) {
      return 'Request failed with status ${response.statusCode}';
    }
    // Backend sends a human-readable message in `detail` (and `error`).
    for (final key in ['detail', 'error']) {
      final value = body[key];
      if (value != null && value.toString().isNotEmpty) return value.toString();
    }
    final errors = <String>[];
    body.forEach((key, value) {
      if (value is List) {
        errors.add('${_capitalize(key)}: ${value.join(", ")}');
      } else {
        errors.add('${_capitalize(key)}: $value');
      }
    });
    return errors.isNotEmpty
        ? errors.join('\n')
        : 'Error ${response.statusCode}: ${response.reasonPhrase}';
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}
