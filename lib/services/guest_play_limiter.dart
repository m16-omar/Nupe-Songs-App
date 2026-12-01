import 'dart:async';

import 'storage_service.dart';

/// Limits how many songs a guest can play on this device (replays count).
/// Signed-in listeners are never limited.
class GuestPlayLimiter {
  GuestPlayLimiter({required this.isSignedIn, StorageService? storage})
      : _storage = storage ?? StorageService();

  static const int limit = 5;
  static const _key = 'guest_play_count';

  final bool Function() isSignedIn;
  final StorageService _storage;
  int _plays = 0;

  int get plays => _plays;

  /// Loads the saved count. It survives signing out and restarting the app.
  Future<void> load() async {
    await _storage.init();
    final saved = _storage.getInt(_key);
    if (saved > _plays) _plays = saved;
  }

  /// Counts one play. Returns false when a guest has none left.
  bool tryPlay() {
    if (isSignedIn()) return true;
    if (_plays >= limit) return false;
    _plays++;
    unawaited(_storage.setInt(_key, _plays));
    return true;
  }
}
