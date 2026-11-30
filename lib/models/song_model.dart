/// One line of lyrics. [time] is when it starts (Duration.zero for
/// plain-text lyrics) and [translation] is the matching English line, if any.
class LyricLine {
  final Duration time;
  final String text;
  final String? translation;

  LyricLine({required this.time, required this.text, this.translation});
}

/// Parses lyrics in LRC format (`[mm:ss.xx] text`, several stamps per line
/// allowed, `[ar:...]`-style tags ignored) or plain text.
class LyricsParser {
  LyricsParser._();

  static final RegExp _stamp = RegExp(r'^\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');
  static final RegExp _meta =
      RegExp(r'^\[(ar|ti|al|au|by|length|offset|re|ve|lang|#):[^\]]*\]$', caseSensitive: false);

  /// Returns (synced, lines). Synced lines are sorted by time.
  static ({bool synced, List<({Duration? time, String text})> lines}) parse(String? raw) {
    final lines = <({Duration? time, String text})>[];
    if (raw == null || raw.trim().isEmpty) return (synced: false, lines: lines);
    var anySynced = false;
    for (final rawLine in raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n')) {
      var line = rawLine.trim();
      if (line.isEmpty || _meta.hasMatch(line)) continue;
      final stamps = <Duration>[];
      RegExpMatch? m;
      while ((m = _stamp.firstMatch(line)) != null) {
        final frac = m!.group(3);
        final ms = frac == null ? 0 : (double.parse('0.$frac') * 1000).round();
        stamps.add(Duration(
          minutes: int.parse(m.group(1)!),
          seconds: int.parse(m.group(2)!),
          milliseconds: ms,
        ));
        line = line.substring(m.group(0)!.length);
      }
      final text = line.trim();
      if (stamps.isEmpty) {
        lines.add((time: null, text: text));
      } else {
        anySynced = true;
        for (final t in stamps) {
          lines.add((time: t, text: text));
        }
      }
    }
    if (anySynced) {
      // Unstamped lines in a synced file show at the start.
      final synced = lines.map((l) => (time: l.time ?? Duration.zero, text: l.text)).toList()
        ..sort((a, b) => a.time.compareTo(b.time));
      return (synced: true, lines: synced);
    }
    return (synced: false, lines: lines.where((l) => l.text.isNotEmpty).toList());
  }
}

class SongModel {
  final String id;
  final String title;
  final String artist;
  final String album;
  final String path;
  final int duration; // in milliseconds
  final String? artworkPath;
  final bool isFavorite;
  final String? lyrics;
  /// English translation of [lyrics] (LRC or plain text), if the studio added one.
  final String? lyricsTranslation;
  final int streamCount;
  final int downloadCount;
  final String? genre;

  SongModel({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required String path,
    required this.duration,
    String? artworkPath,
    this.isFavorite = false,
    this.lyrics,
    this.lyricsTranslation,
    this.streamCount = 0,
    this.downloadCount = 0,
    this.genre,
  })  : path = (path.contains('res.cloudinary.com') && path.contains('/image/upload/'))
            ? path.replaceAll('/image/upload/', '/video/upload/')
            : path,
        artworkPath = (artworkPath == null || artworkPath.isEmpty)
            ? 'assets/images/app_logo.jpeg'
            : artworkPath;

  /// True when the lyrics have timestamps (karaoke-style highlighting).
  bool get hasSyncedLyrics => LyricsParser.parse(lyrics).synced;

  bool get hasTranslation => (lyricsTranslation ?? '').trim().isNotEmpty;

  /// Lyrics as structured lines, each with its English translation when
  /// available (matched by timestamp, or by position for plain text).
  List<LyricLine> get parsedLyrics {
    final main = LyricsParser.parse(lyrics);
    if (main.lines.isEmpty) return [];
    final tr = LyricsParser.parse(lyricsTranslation);
    String? translationFor(int index, Duration? time) {
      if (tr.lines.isEmpty) return null;
      if (main.synced && tr.synced && time != null) {
        // Closest translation line within half a second of this line.
        ({Duration? time, String text})? best;
        var bestGap = const Duration(milliseconds: 501);
        for (final l in tr.lines) {
          final gap = (l.time! - time).abs();
          if (gap < bestGap) {
            bestGap = gap;
            best = l;
          }
        }
        // Both are timed: match by time only (no translation for this moment).
        return (best == null || best.text.isEmpty) ? null : best.text;
      }
      if (index < tr.lines.length) {
        final t = tr.lines[index].text;
        return t.isEmpty ? null : t;
      }
      return null;
    }

    return [
      for (var i = 0; i < main.lines.length; i++)
        LyricLine(
          time: main.lines[i].time ?? Duration.zero,
          text: main.lines[i].text,
          translation: translationFor(i, main.lines[i].time),
        ),
    ];
  }

  factory SongModel.fromJson(Map<String, dynamic> json) {
    String? genreName;
    if (json['genre'] != null) {
      if (json['genre'] is Map) {
        genreName = json['genre']['name'] as String?;
      } else if (json['genre'] is String) {
        genreName = json['genre'] as String;
      }
    }
    return SongModel(
      id: json['id'] as String,
      title: json['title'] as String,
      artist: json['artist'] as String,
      album: json['album'] as String,
      path: json['path'] as String,
      duration: json['duration'] as int,
      artworkPath: json['artworkPath'] as String?,
      isFavorite: json['isFavorite'] as bool? ?? false,
      lyrics: json['lyrics'] as String?,
      lyricsTranslation: json['lyricsTranslation'] as String? ?? json['lyrics_translation'] as String?,
      streamCount: json['streamCount'] as int? ?? json['stream_count'] as int? ?? 0,
      downloadCount: json['downloadCount'] as int? ?? json['download_count'] as int? ?? 0,
      genre: genreName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'album': album,
      'path': path,
      'duration': duration,
      'artworkPath': artworkPath,
      'isFavorite': isFavorite,
      'lyrics': lyrics,
      'lyricsTranslation': lyricsTranslation,
      'streamCount': streamCount,
      'downloadCount': downloadCount,
      'genre': genre,
    };
  }

  SongModel copyWith({
    String? id,
    String? title,
    String? artist,
    String? album,
    String? path,
    int? duration,
    String? artworkPath,
    bool? isFavorite,
    String? lyrics,
    String? lyricsTranslation,
    int? streamCount,
    int? downloadCount,
    String? genre,
  }) {
    return SongModel(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      path: path ?? this.path,
      duration: duration ?? this.duration,
      artworkPath: artworkPath ?? this.artworkPath,
      isFavorite: isFavorite ?? this.isFavorite,
      lyrics: lyrics ?? this.lyrics,
      lyricsTranslation: lyricsTranslation ?? this.lyricsTranslation,
      streamCount: streamCount ?? this.streamCount,
      downloadCount: downloadCount ?? this.downloadCount,
      genre: genre ?? this.genre,
    );
  }
}
