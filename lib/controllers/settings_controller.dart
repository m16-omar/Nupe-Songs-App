import 'dart:async';
import 'package:flutter/material.dart';
import '../services/storage_service.dart';

class SettingsController extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;
  bool _isFirstLaunch = true;
  bool _useEqualizer = false;
  String _equalizerPreset = 'Normal';
  int _crossfadeSeconds = 0;
  // Lyrics display: text size (percent) and which language(s) to show.
  int _lyricsTextScale = 100; // 80 – 160
  String _lyricsLanguage = 'both'; // nupe | en | both
  String _audioQuality = 'High'; // Low, Medium, High
  Duration? _sleepTimerDuration;
  bool _isSleepTimerActive = false;
  Timer? _timer;
  VoidCallback? onSleepTimerExpired;

  String _downloadQuality = 'High';
  bool _downloadOverWifi = true;
  bool _hasUnreadNotifications = true;
  // 3D effects: 'auto' (off when the device asks for reduced motion), 'on', 'off'.
  String _effects3d = 'auto';

  final StorageService _storage = StorageService();
  bool _isStorageInitialized = false;

  ThemeMode get themeMode => _themeMode;
  bool get useEqualizer => _useEqualizer;
  String get equalizerPreset => _equalizerPreset;
  int get crossfadeSeconds => _crossfadeSeconds;
  int get lyricsTextScale => _lyricsTextScale;
  String get lyricsLanguage => _lyricsLanguage;
  String get audioQuality => _audioQuality;
  Duration? get sleepTimerDuration => _sleepTimerDuration;
  bool get isSleepTimerActive => _isSleepTimerActive;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get isFirstLaunch => _isFirstLaunch;

  String get downloadQuality => _downloadQuality;
  bool get downloadOverWifi => _downloadOverWifi;
  bool get hasUnreadNotifications => _hasUnreadNotifications;
  String get effects3d => _effects3d;

  /// Whether the 3D hero, card tilt, glow and moving backdrop are on.
  /// Auto turns them off when the system asks for reduced motion.
  bool effects3dEnabled(BuildContext context) {
    if (_effects3d == 'on') return true;
    if (_effects3d == 'off') return false;
    return !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
  }

  void setEffects3d(String mode) async {
    if (!const {'auto', 'on', 'off'}.contains(mode)) return;
    _effects3d = mode;
    notifyListeners();
    await _ensureStorage();
    await _storage.setString('settings_effects_3d', mode);
  }

  Future<void> _ensureStorage() async {
    if (!_isStorageInitialized) {
      await _storage.init();
      _isStorageInitialized = true;
    }
  }

  Future<void> loadSettings() async {
    await _ensureStorage();
    _isFirstLaunch = _storage.getBool('settings_is_first_launch', defaultValue: true);
    
    final themeStr = _storage.getString('settings_theme_mode') ?? 'system';
    if (themeStr == 'dark') {
      _themeMode = ThemeMode.dark;
    } else if (themeStr == 'light') {
      _themeMode = ThemeMode.light;
    } else {
      _themeMode = ThemeMode.system;
    }
    
    _useEqualizer = _storage.getBool('settings_use_equalizer', defaultValue: false);
    _equalizerPreset = _storage.getString('settings_equalizer_preset') ?? 'Normal';
    _crossfadeSeconds = _storage.getInt('settings_crossfade_seconds', defaultValue: 0);
    _lyricsTextScale = _storage.getInt('settings_lyrics_text_scale', defaultValue: 100).clamp(80, 160);
    final lang = _storage.getString('settings_lyrics_language');
    _lyricsLanguage = const {'nupe', 'en', 'both'}.contains(lang) ? lang! : 'both';
    _audioQuality = _storage.getString('settings_audio_quality') ?? 'High';
    _downloadQuality = _storage.getString('settings_download_quality') ?? 'High';
    _downloadOverWifi = _storage.getBool('settings_download_over_wifi', defaultValue: true);
    _hasUnreadNotifications = _storage.getBool('settings_has_unread_notifications', defaultValue: true);
    final fx = _storage.getString('settings_effects_3d');
    _effects3d = const {'auto', 'on', 'off'}.contains(fx) ? fx! : 'auto';
    notifyListeners();
  }

  void completeOnboarding() async {
    _isFirstLaunch = false;
    notifyListeners();
    await _ensureStorage();
    await _storage.setBool('settings_is_first_launch', false);
  }

  void toggleTheme(bool isDark) async {
    _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    await _ensureStorage();
    await _storage.setString('settings_theme_mode', isDark ? 'dark' : 'light');
  }

  void setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _ensureStorage();
    String themeStr = 'system';
    if (mode == ThemeMode.dark) themeStr = 'dark';
    if (mode == ThemeMode.light) themeStr = 'light';
    await _storage.setString('settings_theme_mode', themeStr);
  }

  void toggleEqualizer(bool value) async {
    _useEqualizer = value;
    notifyListeners();
    await _ensureStorage();
    await _storage.setBool('settings_use_equalizer', value);
  }

  void setAudioQuality(String quality) async {
    _audioQuality = quality;
    notifyListeners();
    await _ensureStorage();
    await _storage.setString('settings_audio_quality', quality);
  }

  void setDownloadQuality(String quality) async {
    _downloadQuality = quality;
    notifyListeners();
    await _ensureStorage();
    await _storage.setString('settings_download_quality', quality);
  }

  void toggleDownloadOverWifi(bool value) async {
    _downloadOverWifi = value;
    notifyListeners();
    await _ensureStorage();
    await _storage.setBool('settings_download_over_wifi', value);
  }

  void markNotificationsRead() async {
    _hasUnreadNotifications = false;
    notifyListeners();
    await _ensureStorage();
    await _storage.setBool('settings_has_unread_notifications', false);
  }

  void setEqualizerPreset(String preset) async {
    _equalizerPreset = preset;
    notifyListeners();
    await _ensureStorage();
    await _storage.setString('settings_equalizer_preset', preset);
  }

  void setCrossfadeSeconds(int seconds) async {
    _crossfadeSeconds = seconds;
    notifyListeners();
    await _ensureStorage();
    await _storage.setInt('settings_crossfade_seconds', seconds);
  }

  void setLyricsTextScale(int percent) async {
    _lyricsTextScale = percent.clamp(80, 160);
    notifyListeners();
    await _ensureStorage();
    await _storage.setInt('settings_lyrics_text_scale', _lyricsTextScale);
  }

  void setLyricsLanguage(String language) async {
    if (!const {'nupe', 'en', 'both'}.contains(language)) return;
    _lyricsLanguage = language;
    notifyListeners();
    await _ensureStorage();
    await _storage.setString('settings_lyrics_language', language);
  }

  void startSleepTimer(Duration duration) {
    _timer?.cancel();
    _sleepTimerDuration = duration;
    _isSleepTimerActive = true;
    notifyListeners();

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_sleepTimerDuration == null || _sleepTimerDuration!.inSeconds <= 1) {
        _timer?.cancel();
        _timer = null;
        _sleepTimerDuration = null;
        _isSleepTimerActive = false;
        notifyListeners();
        onSleepTimerExpired?.call();
      } else {
        _sleepTimerDuration = _sleepTimerDuration! - const Duration(seconds: 1);
        notifyListeners();
      }
    });
  }

  void cancelSleepTimer() {
    _timer?.cancel();
    _timer = null;
    _sleepTimerDuration = null;
    _isSleepTimerActive = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
