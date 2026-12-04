import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/constants/api_constants.dart';
import '../core/network/api_session.dart';
import '../models/song_model.dart';
import '../models/album_model.dart';
import '../models/artist_model.dart';
import '../models/genre_model.dart';
import '../models/playlist_model.dart';
import '../services/download_service.dart';
import '../services/storage_service.dart';

class MusicController extends ChangeNotifier {
  MusicController({DownloadService? downloads}) : _downloads = downloads ?? DownloadService();

  final DownloadService _downloads;
  final Set<String> _downloadingIds = {};
  final StorageService _storage = StorageService();
  bool _isStorageInitialized = false;
  List<String> _downloadedSongIds = [];

  List<SongModel> _songs = [];
  List<AlbumModel> _albums = [];
  List<ArtistModel> _artists = [];
  List<GenreModel> _genres = [];
  List<PlaylistModel> _featuredPlaylists = [];
  final Set<String> _favoriteIds = {};
  bool _isLoading = false;
  int? _activePort;
  String? _activeHost;

  List<SongModel> get songs => _songs;
  List<AlbumModel> get albums => _albums;
  List<ArtistModel> get artists => _artists;
  List<GenreModel> get genres => _genres;

  /// Published playlists curated in Nupe Studio (featured ones first).
  List<PlaylistModel> get featuredPlaylists => _featuredPlaylists;
  bool get isLoading => _isLoading;
  List<String> get downloadedSongIds => _downloadedSongIds;

  /// Space used by downloaded songs, in bytes.
  int get downloadedBytes => _downloads.totalBytes;

  /// Downloads need the app's private storage, which the web build doesn't have.
  bool get canDownload => !kIsWeb;

  bool isDownloading(String songId) => _downloadingIds.contains(songId);

  /// The copy saved inside the app, or null when the song has to be streamed.
  String? localPathFor(SongModel song) => _downloads.pathFor(song.id, song.path);

  Future<void> _ensureStorage() async {
    if (!_isStorageInitialized) {
      await _storage.init();
      _isStorageInitialized = true;
    }
  }

  List<SongModel> get latestSongs {
    final list = List<SongModel>.from(_songs);
    list.sort((a, b) {
      final idA = int.tryParse(a.id) ?? 0;
      final idB = int.tryParse(b.id) ?? 0;
      return idB.compareTo(idA);
    });
    return list;
  }

  List<SongModel> get popularSongs {
    final list = List<SongModel>.from(_songs);
    list.sort((a, b) {
      final scoreA = a.streamCount + a.downloadCount;
      final scoreB = b.streamCount + b.downloadCount;
      return scoreB.compareTo(scoreA);
    });
    return list;
  }

  Future<void> logPlay(String songId) async {
    try {
      final Uri uri;
      if (ApiConstants.useLiveBackend) {
        uri = Uri.parse('${ApiConstants.baseUrl}/songs/$songId/play');
      } else {
        final port = _activePort ?? await _findActivePort();
        if (port == null) return;
        final host = _activeHost ?? ApiConstants.localHost;
        uri = Uri.parse('http://$host:$port/api/songs/$songId/play');
      }
      
      // Bearer token attributes the play/download to the signed-in listener.
      final response = await http.post(uri, headers: ApiSession.headers());
      if (kDebugMode) {
        print('Logged play for song $songId: status ${response.statusCode}');
      }
      
      final index = _songs.indexWhere((s) => s.id == songId);
      if (index != -1) {
        _songs[index] = _songs[index].copyWith(
          streamCount: _songs[index].streamCount + 1,
        );
        notifyListeners();
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error logging play to backend: $e');
      }
    }
  }

  Future<void> logDownload(String songId) async {
    try {
      final Uri uri;
      if (ApiConstants.useLiveBackend) {
        uri = Uri.parse('${ApiConstants.baseUrl}/songs/$songId/download');
      } else {
        final port = _activePort ?? await _findActivePort();
        if (port == null) return;
        final host = _activeHost ?? ApiConstants.localHost;
        uri = Uri.parse('http://$host:$port/api/songs/$songId/download');
      }
      
      // Bearer token attributes the play/download to the signed-in listener.
      final response = await http.post(uri, headers: ApiSession.headers());
      if (kDebugMode) {
        print('Logged download for song $songId: status ${response.statusCode}');
      }
      
      final index = _songs.indexWhere((s) => s.id == songId);
      if (index != -1) {
        _songs[index] = _songs[index].copyWith(
          downloadCount: _songs[index].downloadCount + 1,
        );
        notifyListeners();
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error logging download to backend: $e');
      }
    }
  }

  String _normalizeUrl(String? url, String host, int port) {
    if (url == null || url.isEmpty) return '';
    String normalized = url.trim();

    // 1. Unwrap duplicated Cloudinary / HTTP prefixes (e.g., https://.../image/upload/https:/...)
    while (normalized.contains('http', 10)) {
      final lastHttpIndex = normalized.lastIndexOf('http');
      normalized = normalized.substring(lastHttpIndex);
      if (normalized.startsWith('https:/') && !normalized.startsWith('https://')) {
        normalized = normalized.replaceFirst('https:/', 'https://');
      } else if (normalized.startsWith('http:/') && !normalized.startsWith('http://')) {
        normalized = normalized.replaceFirst('http:/', 'http://');
      }
    }

    // 2. Resolve relative or localhost URLs
    if (ApiConstants.useLiveBackend) {
      if (normalized.startsWith('/')) {
        normalized = '${ApiConstants.serverOrigin}$normalized';
      } else {
        final regExp = RegExp(r'https?://(localhost|127\.0\.0\.1|10\.0\.2\.2)(:\d+)?');
        normalized = normalized.replaceAllMapped(regExp, (match) => ApiConstants.serverOrigin);
      }
    } else {
      if (normalized.startsWith('/')) {
        normalized = 'http://$host:$port$normalized';
      } else {
        final regExp = RegExp(r'https?://(localhost|127\.0\.0\.1|10\.0\.2\.2)(:\d+)?');
        normalized = normalized.replaceAllMapped(regExp, (match) => 'http://$host:$port');
      }
    }

    // 3. For Cloudinary image/artwork URLs: clean up random hash suffixes and ensure valid image format
    if (normalized.contains('res.cloudinary.com') && normalized.contains('/image/upload/')) {
      final uri = Uri.tryParse(normalized);
      if (uri != null && uri.pathSegments.isNotEmpty) {
        final pathSegments = List<String>.from(uri.pathSegments);
        String lastSegment = pathSegments.last;
        final hasExtension = RegExp(r'\.(jpg|jpeg|png|webp|gif|svg)$', caseSensitive: false).hasMatch(lastSegment);
        if (!hasExtension) {
          // Strip random upload hash (e.g. _esyk97, _kbok7r)
          lastSegment = lastSegment.replaceAll(RegExp(r'_[a-zA-Z0-9]{5,8}$'), '');
          lastSegment = '$lastSegment.png';
          pathSegments[pathSegments.length - 1] = lastSegment;
          normalized = uri.replace(pathSegments: pathSegments).toString();
        }
      }
    }

    return normalized;
  }

  String _normalizeAudioUrl(String? url, String host, int port) {
    String normalized = url?.trim() ?? '';
    if (normalized.isEmpty) return '';

    // Unwrap duplicate prefixes first
    while (normalized.contains('http', 10)) {
      final lastHttpIndex = normalized.lastIndexOf('http');
      normalized = normalized.substring(lastHttpIndex);
      if (normalized.startsWith('https:/') && !normalized.startsWith('https://')) {
        normalized = normalized.replaceFirst('https:/', 'https://');
      } else if (normalized.startsWith('http:/') && !normalized.startsWith('http://')) {
        normalized = normalized.replaceFirst('http:/', 'http://');
      }
    }

    normalized = _normalizeUrl(normalized, host, port);

    // Audio files in Cloudinary must use /video/upload/
    if (normalized.contains('res.cloudinary.com') && normalized.contains('/image/upload/')) {
      normalized = normalized.replaceAll('/image/upload/', '/video/upload/');
    }
    return normalized;
  }

  Future<int?> _findActivePort() async {
    final host = ApiConstants.localHost;
    final ports = [8082, 8000];
    for (final port in ports) {
      try {
        if (kDebugMode) {
          print('Probing port $port via socket connection...');
        }
        final socket = await Socket.connect(host, port, timeout: const Duration(seconds: 2));
        socket.destroy();
        if (kDebugMode) {
          print('Socket connection succeeded on port $port! Server is listening.');
        }
        return port;
      } catch (e) {
        if (kDebugMode) {
          print('Socket probe failed for port $port: $e');
        }
      }
    }
    return null;
  }

  Future<void> loadMusic() async {
    _isLoading = true;
    notifyListeners();

    await _ensureStorage();
    try {
      if (canDownload) await _downloads.init();
    } catch (e) {
      if (kDebugMode) {
        print('Download storage is unavailable: $e');
      }
    }
    final cachedIds = _storage.getString('music_downloaded_ids');
    _downloadedSongIds = cachedIds != null ? List<String>.from(jsonDecode(cachedIds)) : [];

    try {
      final catalog = await _fetchCatalog();
      if (catalog != null) {
        _applyCatalog(catalog);
        await _storage.setString(_catalogCacheKey, jsonEncode(catalog));
        if (kDebugMode) {
          print('Loaded catalog from backend: ${_songs.length} songs, ${_albums.length} albums, '
              '${_artists.length} artists, ${_genres.length} genres, ${_featuredPlaylists.length} playlists.');
        }
      } else {
        _restoreCachedCatalog();
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error fetching catalog from backend: $e. Using cached catalog.');
      }
      _restoreCachedCatalog();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  static const _catalogCacheKey = 'music_catalog_cache';

  /// Fetches every public catalog resource in parallel. Songs, albums and
  /// artists are required; genres and playlists are optional extras.
  /// Returns the raw JSON (plus the host/port used) or null if unreachable.
  Future<Map<String, dynamic>?> _fetchCatalog() async {
    String base;
    String host = '';
    int port = 0;
    if (ApiConstants.useLiveBackend) {
      base = ApiConstants.baseUrl;
    } else {
      final found = await _findActivePort();
      _activePort = found;
      if (found == null) return null;
      host = ApiConstants.localHost;
      _activeHost = host;
      port = found;
      base = 'http://$host:$port/api';
    }

    const resources = ['songs', 'albums', 'artists', 'genres', 'playlists'];
    final responses = await Future.wait(
      resources.map((r) => http.get(Uri.parse('$base/$r'), headers: ApiSession.headers())),
    ).timeout(const Duration(seconds: 30));

    for (var i = 0; i < 3; i++) {
      if (responses[i].statusCode != 200) return null;
    }

    final catalog = <String, dynamic>{'host': host, 'port': port};
    for (var i = 0; i < resources.length; i++) {
      final res = responses[i];
      dynamic body;
      if (res.statusCode == 200) {
        try {
          body = jsonDecode(res.body);
        } catch (_) {}
      }
      catalog[resources[i]] = body is List ? body : <dynamic>[];
    }
    return catalog;
  }

  void _restoreCachedCatalog() {
    final cached = _storage.getString(_catalogCacheKey);
    if (cached == null) return;
    try {
      _applyCatalog(Map<String, dynamic>.from(jsonDecode(cached)));
    } catch (e) {
      if (kDebugMode) {
        print('Cached catalog is unreadable: $e');
      }
    }
  }

  void _applyCatalog(Map<String, dynamic> catalog) {
    final host = catalog['host'] as String? ?? '';
    final port = (catalog['port'] as num?)?.toInt() ?? 0;
    List<dynamic> list(String key) => (catalog[key] as List?) ?? const [];

    final songs = <SongModel>[];
    for (final s in list('songs')) {
      if (s is! Map) continue;
      songs.add(SongModel(
        id: s['id'].toString(),
        title: s['title'] as String? ?? 'Untitled',
        artist: _nameOf(s['artist'], 'Unknown Artist'),
        album: _nameOf(s['album'], 'Single'),
        path: _normalizeAudioUrl(s['stream_url'] as String? ?? s['audio_file'] as String? ?? '', host, port),
        duration: (s['duration_ms'] as num?)?.toInt() ?? 180000,
        artworkPath: _normalizeUrl(s['artwork_url'] as String? ?? s['artwork'] as String?, host, port),
        isFavorite: _favoriteIds.contains(s['id'].toString()),
        lyrics: _offlineLyricsOr(s['id'].toString(), 'lyrics', s['lyrics'] as String?),
        lyricsTranslation: _offlineLyricsOr(
            s['id'].toString(), 'translation', s['lyrics_translation'] as String?),
        streamCount: (s['stream_count'] as num?)?.toInt() ?? 0,
        downloadCount: (s['download_count'] as num?)?.toInt() ?? 0,
        genre: _genreName(s['genre']),
      ));
    }

    final albums = <AlbumModel>[];
    for (final a in list('albums')) {
      if (a is! Map) continue;
      final name = a['name'] as String? ?? 'Album';
      albums.add(AlbumModel(
        id: a['id'].toString(),
        name: name,
        artist: _nameOf(a['artist'], 'Unknown Artist'),
        artworkPath: _normalizeUrl(a['artwork'] as String?, host, port),
        releaseYear: (a['release_year'] as num?)?.toInt(),
        songIds: songs.where((s) => s.album.toLowerCase() == name.toLowerCase()).map((s) => s.id).toList(),
      ));
    }

    final artists = <ArtistModel>[];
    for (final a in list('artists')) {
      if (a is! Map) continue;
      final name = (a['name'] as String? ?? 'Artist').toLowerCase();
      final bio = (a['bio'] as String?)?.trim();
      artists.add(ArtistModel(
        id: a['id'].toString(),
        name: a['name'] as String? ?? 'Artist',
        imagePath: _normalizeUrl(a['image'] as String?, host, port),
        bio: (bio == null || bio.isEmpty) ? null : bio,
        songIds: songs.where((s) => s.artist.toLowerCase() == name).map((s) => s.id).toList(),
        albumIds: albums.where((al) => al.artist.toLowerCase() == name).map((al) => al.id).toList(),
      ));
    }

    final genres = list('genres').whereType<Map>().map((g) => GenreModel.fromJson(Map<String, dynamic>.from(g))).toList();

    final songIds = songs.map((s) => s.id).toSet();
    final playlists = <PlaylistModel>[];
    for (final p in list('playlists')) {
      if (p is! Map) continue;
      final ids = <String>[
        for (final item in (p['songs'] as List?) ?? (p['song_ids'] as List?) ?? const [])
          (item is Map ? item['id'] : item).toString(),
      ].where(songIds.contains).toList();
      if (ids.isEmpty) continue;
      final cover = _normalizeUrl(p['cover'] as String?, host, port);
      playlists.add(PlaylistModel(
        id: 'studio_${p['id']}',
        name: p['name'] as String? ?? 'Playlist',
        description: (p['description'] as String?)?.trim(),
        songIds: ids,
        artworkPath: cover.isNotEmpty ? cover : songs.firstWhere((s) => s.id == ids.first).artworkPath,
        createdAt: DateTime.tryParse(p['created_at'] as String? ?? '') ?? DateTime.now(),
      ));
    }

    _songs = songs;
    _albums = albums;
    _artists = artists;
    _genres = genres;
    _featuredPlaylists = playlists;
  }

  static String _nameOf(dynamic value, String fallback) {
    if (value is Map) return (value['name'] as String?) ?? fallback;
    if (value is String && value.isNotEmpty) return value;
    return fallback;
  }

  /// Songs in a Nupe Studio playlist, in playlist order.
  List<SongModel> songsForPlaylist(PlaylistModel playlist) => [
        for (final id in playlist.songIds) ..._songs.where((s) => s.id == id),
      ];

  /// Genre filter options: Studio genres that have songs (in Studio order),
  /// followed by any other genres songs are tagged with.
  List<String> get genreNames {
    final used = <String>{
      for (final s in _songs)
        if (s.genre != null && s.genre!.isNotEmpty) s.genre!,
    };
    final ordered = <String>[
      for (final g in _genres)
        if (used.any((u) => u.toLowerCase() == g.name.toLowerCase())) g.name,
    ];
    for (final u in used) {
      if (!ordered.any((o) => o.toLowerCase() == u.toLowerCase())) ordered.add(u);
    }
    return ordered;
  }

  void toggleFavorite(String songId) {
    final index = _songs.indexWhere((song) => song.id == songId);
    if (index != -1) {
      final favorite = !_songs[index].isFavorite;
      _songs[index] = _songs[index].copyWith(isFavorite: favorite);
      // Remember across catalog refreshes.
      favorite ? _favoriteIds.add(songId) : _favoriteIds.remove(songId);
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Offline lyrics: downloaded songs keep a copy of their lyrics (and English
  // translation) so they still show when the catalog can't be loaded.
  // ---------------------------------------------------------------------------
  static const _offlineLyricsKey = 'music_downloaded_lyrics';
  Map<String, dynamic>? _offlineLyricsCache;

  Map<String, dynamic> get _offlineLyrics {
    if (_offlineLyricsCache != null) return _offlineLyricsCache!;
    try {
      final raw = _storage.getString(_offlineLyricsKey);
      _offlineLyricsCache = raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw));
    } catch (_) {
      _offlineLyricsCache = {};
    }
    return _offlineLyricsCache!;
  }

  /// Server value when present, otherwise the saved offline copy.
  String? _offlineLyricsOr(String songId, String field, String? fromServer) {
    if (fromServer != null && fromServer.trim().isNotEmpty) return fromServer;
    try {
      final saved = _offlineLyrics[songId];
      if (saved is Map && saved[field] is String) return saved[field] as String;
    } catch (_) {}
    return fromServer;
  }

  Future<void> _saveOfflineLyrics(String songId) async {
    final song = _songs.where((s) => s.id == songId).firstOrNull;
    if (song == null) return;
    if ((song.lyrics ?? '').trim().isEmpty && !song.hasTranslation) return;
    _offlineLyrics[songId] = {'lyrics': song.lyrics, 'translation': song.lyricsTranslation};
    await _storage.setString(_offlineLyricsKey, jsonEncode(_offlineLyrics));
  }

  Future<void> _removeOfflineLyrics(String songId) async {
    if (_offlineLyrics.remove(songId) != null) {
      await _storage.setString(_offlineLyricsKey, jsonEncode(_offlineLyrics));
    }
  }

  /// Saves a song inside the app (never in the user's own storage).
  /// Returns false if the audio couldn't be downloaded.
  Future<bool> downloadSong(String songId) async {
    // Browsers have no private app storage to save songs into.
    if (!canDownload) return false;
    final song = _songs.where((s) => s.id == songId).firstOrNull;
    if (song == null || !_downloadingIds.add(songId)) return false;
    notifyListeners();
    try {
      await _ensureStorage();
      await _downloads.save(songId, song.path);
      if (!_downloadedSongIds.contains(songId)) _downloadedSongIds.add(songId);
      await _storage.setString('music_downloaded_ids', jsonEncode(_downloadedSongIds));
      await _saveOfflineLyrics(songId);
      notifyListeners();
      // Report to the backend so download analytics stay accurate.
      unawaited(logDownload(songId));
      return true;
    } catch (e) {
      if (kDebugMode) {
        print('Download of song $songId failed: $e');
      }
      return false;
    } finally {
      _downloadingIds.remove(songId);
      notifyListeners();
    }
  }

  static String? _genreName(dynamic genre) {
    if (genre is Map) return genre['name'] as String?;
    if (genre is String && genre.isNotEmpty) return genre;
    return null;
  }

  Future<void> deleteDownloadedSong(String songId) async {
    await _ensureStorage();
    if (_downloadedSongIds.contains(songId)) {
      _downloadedSongIds.remove(songId);
      await _downloads.remove(songId);
      await _storage.setString('music_downloaded_ids', jsonEncode(_downloadedSongIds));
      await _removeOfflineLyrics(songId);
      notifyListeners();
    }
  }

  Future<void> clearDownloadedSongIds() async {
    await _ensureStorage();
    _downloadedSongIds.clear();
    await _downloads.clear();
    await _storage.setString('music_downloaded_ids', jsonEncode(_downloadedSongIds));
    _offlineLyricsCache = {};
    await _storage.remove(_offlineLyricsKey);
    notifyListeners();
  }
}
