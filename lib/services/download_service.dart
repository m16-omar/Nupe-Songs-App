import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Keeps downloaded songs in the app's private storage. Other apps, the Files
/// app and the gallery can't see them, and uninstalling the app removes them.
class DownloadService {
  DownloadService({http.Client Function()? client, Future<Directory> Function()? directory})
      : _client = client ?? http.Client.new,
        _directory = directory ?? getApplicationSupportDirectory;

  final http.Client Function() _client;
  final Future<Directory> Function() _directory;

  Directory? _dir;
  final Map<String, int> _sizes = {};

  /// Total size of the saved songs, in bytes.
  int get totalBytes => _sizes.values.fold(0, (a, b) => a + b);

  Future<void> init() async {
    if (_dir != null) return;
    final dir = Directory(p.join((await _directory()).path, 'downloads'));
    await dir.create(recursive: true);
    await for (final f in dir.list()) {
      if (f is! File) continue;
      if (f.path.endsWith('.part')) {
        await f.delete(); // interrupted download
      } else {
        _sizes[p.basename(f.path)] = await f.length();
      }
    }
    _dir = dir;
  }

  /// Local file of [songId], or null when it isn't saved (or the studio has
  /// since replaced its audio, which changes [url]).
  String? pathFor(String songId, String url) {
    final name = _fileName(songId, url);
    return _dir != null && _sizes.containsKey(name) ? p.join(_dir!.path, name) : null;
  }

  /// Downloads [url] into private storage. Throws if it can't be completed.
  Future<void> save(String songId, String url) async {
    await init();
    final name = _fileName(songId, url);
    if (_sizes.containsKey(name)) return;
    final part = File(p.join(_dir!.path, '$name.part'));
    final client = _client();
    try {
      final res = await client
          .send(http.Request('GET', Uri.parse(url)))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw HttpException('Status ${res.statusCode}');
      final sink = part.openWrite();
      try {
        await sink.addStream(res.stream.timeout(const Duration(seconds: 30)));
      } finally {
        await sink.close();
      }
      final size = await part.length();
      if (size == 0 || (res.contentLength != null && size != res.contentLength)) {
        throw const HttpException('Incomplete download');
      }
      await remove(songId); // older version of the same song
      await part.rename(p.join(_dir!.path, name));
      _sizes[name] = size;
    } catch (_) {
      if (await part.exists()) await part.delete();
      rethrow;
    } finally {
      client.close();
    }
  }

  Future<void> remove(String songId) async {
    await init();
    final prefix = '${_safe(songId)}_';
    for (final name in _sizes.keys.where((n) => n.startsWith(prefix)).toList()) {
      await _delete(name);
    }
  }

  Future<void> clear() async {
    await init();
    for (final name in _sizes.keys.toList()) {
      await _delete(name);
    }
  }

  Future<void> _delete(String name) async {
    _sizes.remove(name);
    final f = File(p.join(_dir!.path, name));
    if (await f.exists()) await f.delete();
  }

  static String _safe(String id) => id.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '-');

  static String _fileName(String songId, String url) {
    var hash = 0x811c9dc5; // FNV-1a: stable across app restarts
    for (final c in url.codeUnits) {
      hash = ((hash ^ c) * 0x01000193) & 0xffffffff;
    }
    // iOS needs the audio extension to recognise the format.
    final ext = RegExp(r'\.(mp3|m4a|aac|wav|ogg|flac)$', caseSensitive: false)
            .firstMatch(url.split('?').first)
            ?.group(0)
            ?.toLowerCase() ??
        '.mp3';
    return '${_safe(songId)}_${hash.toRadixString(16)}$ext';
  }
}
