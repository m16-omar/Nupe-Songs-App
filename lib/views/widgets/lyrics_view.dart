import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/player_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../models/song_model.dart';

/// Brand colours (same as the player screen).
const Color _nupeBlue = Color(0xFFC9962B);
const Color _nupeGreen = Color(0xFF389F38);

/// Index of the lyric line playing at [position] (-1 before the first line).
int activeLyricIndex(List<LyricLine> lines, Duration position) {
  var lo = 0, hi = lines.length - 1, ans = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (lines[mid].time <= position) {
      ans = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return ans;
}

/// Lyrics for [song], karaoke-style when they have timestamps:
/// the current line is highlighted and kept in view, tapping a line jumps
/// the song there, and scrolling by hand pauses the auto-follow for a moment.
/// Plain-text lyrics are shown as a normal readable page.
class LyricsView extends StatefulWidget {
  const LyricsView({
    super.key,
    required this.song,
    required this.position,
    required this.onSeek,
    required this.isDark,
    this.textScale = 1.0,
    this.language = 'both',
    this.large = false,
  });

  final SongModel song;
  final Duration position;
  final ValueChanged<Duration> onSeek;
  final bool isDark;

  /// 0.8 – 1.6
  final double textScale;

  /// nupe | en | both
  final String language;

  /// Full-screen layout (bigger text, more spacing).
  final bool large;

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  final ScrollController _scroll = ScrollController();
  List<LyricLine> _lines = const [];
  bool _synced = false;
  String _cacheKey = '';
  List<GlobalKey> _keys = const [];
  int _lastActive = -2;
  bool _follow = true;
  Timer? _resumeTimer;

  void _prepare() {
    final key = '${widget.song.id}|${widget.song.lyrics.hashCode}|${widget.song.lyricsTranslation.hashCode}';
    if (key == _cacheKey) return;
    _cacheKey = key;
    _lines = widget.song.parsedLyrics;
    _synced = widget.song.hasSyncedLyrics;
    _keys = List.generate(_lines.length, (_) => GlobalKey());
    _lastActive = -2;
    _follow = true;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _resumeTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToActive(int index, {bool animate = true}) {
    if (index < 0 || index >= _keys.length) return;
    final ctx = _keys[index].currentContext;
    if (ctx == null) {
      // Not built yet (far away in the list): jump roughly, then refine.
      if (_scroll.hasClients && _lines.isNotEmpty) {
        final max = _scroll.position.maxScrollExtent;
        _scroll.jumpTo((max * index / _lines.length).clamp(0.0, max));
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive(index, animate: animate));
      }
      return;
    }
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.42,
      duration: animate ? const Duration(milliseconds: 450) : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  bool _onScroll(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _resumeTimer?.cancel();
      if (_follow) setState(() => _follow = false);
    } else if (n is ScrollEndNotification && !_follow) {
      _resumeTimer?.cancel();
      _resumeTimer = Timer(const Duration(seconds: 4), _resumeFollow);
    }
    return false;
  }

  void _resumeFollow() {
    if (!mounted) return;
    setState(() => _follow = true);
    _scrollToActive(activeLyricIndex(_lines, widget.position));
  }

  // Text shown for a line in the chosen language.
  ({String main, String? sub}) _textsFor(LyricLine line) {
    final tr = line.translation;
    final main = line.text.isEmpty ? '♪' : line.text;
    switch (widget.language) {
      case 'en':
        return (main: (tr == null || tr.isEmpty) ? main : tr, sub: null);
      case 'nupe':
        return (main: main, sub: null);
      default:
        return (main: main, sub: (tr == null || tr.isEmpty || tr == line.text) ? null : tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    _prepare();
    final isDark = widget.isDark;
    final strong = isDark ? Colors.white : _nupeBlue;
    final body = isDark ? Colors.white : const Color(0xFF17140D);
    final base = (widget.large ? 22.0 : 17.0) * widget.textScale;

    if (_lines.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lyrics_outlined, size: 40, color: body.withValues(alpha: 0.25)),
              const SizedBox(height: 10),
              Text(
                'Lyrics not available for this song yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: body.withValues(alpha: 0.5), fontSize: 15),
              ),
            ],
          ),
        ),
      );
    }

    // ---- Plain-text lyrics: a normal readable page ----
    if (!_synced) {
      return ListView(
        controller: _scroll,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(22, widget.large ? 24 : 28, 22, 40),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.notes_rounded, size: 14, color: body.withValues(alpha: 0.4)),
                const SizedBox(width: 6),
                Text('Lyrics (not time-synced)',
                    style: TextStyle(color: body.withValues(alpha: 0.45), fontSize: 12)),
              ],
            ),
          ),
          for (final line in _lines) ...[
            Builder(builder: (_) {
              final t = _textsFor(line);
              return Padding(
                padding: EdgeInsets.only(bottom: t.sub == null ? 10 : 14),
                child: Column(
                  children: [
                    Text(t.main,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: body.withValues(alpha: 0.88),
                            fontSize: base * 0.95,
                            height: 1.4,
                            fontWeight: FontWeight.w600)),
                    if (t.sub != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(t.sub!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _nupeGreen, fontSize: base * 0.72, height: 1.35)),
                      ),
                  ],
                ),
              );
            }),
          ],
        ],
      );
    }

    // ---- Synced (karaoke) lyrics ----
    final active = activeLyricIndex(_lines, widget.position);
    if (active != _lastActive) {
      final first = _lastActive == -2;
      _lastActive = active;
      if (_follow) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToActive(active < 0 ? 0 : active, animate: !first);
        });
      }
    }

    final inherited = DefaultTextStyle.of(context).style;
    return LayoutBuilder(builder: (context, box) {
      final edge = box.maxHeight * 0.4;
      return Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: ListView.builder(
              controller: _scroll,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(20, edge, 20, edge),
              itemCount: _lines.length,
              itemBuilder: (context, i) {
                final line = _lines[i];
                final t = _textsFor(line);
                final isActive = i == active;
                final isPast = i < active;
                final color = isActive
                    ? strong
                    : body.withValues(alpha: isPast ? 0.42 : 0.3);
                return Semantics(
                  button: true,
                  label: 'Jump to ${t.main}',
                  child: InkWell(
                    key: _keys[i],
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      widget.onSeek(line.time);
                      _resumeTimer?.cancel();
                      setState(() => _follow = true);
                      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive(i));
                    },
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: widget.large ? 10 : 8, horizontal: 6),
                      child: Column(
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOut,
                            textAlign: TextAlign.center,
                            style: inherited.merge(TextStyle(
                              color: color,
                              fontSize: isActive ? base * 1.22 : base,
                              fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                              height: 1.3,
                            )),
                            child: Text(t.main, textAlign: TextAlign.center),
                          ),
                          if (t.sub != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 260),
                                textAlign: TextAlign.center,
                                style: inherited.merge(TextStyle(
                                  color: isActive ? _nupeGreen : _nupeGreen.withValues(alpha: 0.45),
                                  fontSize: base * (isActive ? 0.8 : 0.72),
                                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                                  height: 1.3,
                                )),
                                child: Text(t.sub!, textAlign: TextAlign.center),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (!_follow)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Center(
                child: Material(
                  color: isDark ? Colors.white.withValues(alpha: 0.12) : _nupeBlue.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _resumeFollow,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.my_location_rounded, size: 15, color: Colors.white),
                          SizedBox(width: 6),
                          Text('Back to current line',
                              style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// One-line "now singing" ticker shown over the artwork on the player.
class LyricsTicker extends StatelessWidget {
  const LyricsTicker({super.key, required this.song, required this.position, required this.language, this.onTap});

  final SongModel song;
  final Duration position;
  final String language;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (!song.hasSyncedLyrics) return const SizedBox.shrink();
    final lines = song.parsedLyrics;
    final i = activeLyricIndex(lines, position);
    if (i < 0) return const SizedBox.shrink();
    final line = lines[i];
    final tr = line.translation;
    final main = language == 'en' && tr != null && tr.isNotEmpty ? tr : (line.text.isEmpty ? '♪' : line.text);
    final sub = language == 'both' && tr != null && tr.isNotEmpty && tr != line.text ? tr : null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 34, 18, 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.72)],
          ),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(anim),
              child: child,
            ),
          ),
          child: Column(
            key: ValueKey('${song.id}-$i-$language'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(main,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700, height: 1.25)),
              if (sub != null)
                Text(sub,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFFB9F5B9), fontSize: 12.5, height: 1.3)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet: lyrics text size and language.
void showLyricsSettingsSheet(BuildContext context, SongModel song) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      return Consumer<SettingsController>(
        builder: (ctx, settings, _) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final muted = isDark ? Colors.white60 : const Color(0xFF6F6656);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Lyrics', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 16),
                  Text('Language', style: TextStyle(fontSize: 13, color: muted, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'nupe', label: Text('Nupe')),
                        ButtonSegment(value: 'en', label: Text('English')),
                        ButtonSegment(value: 'both', label: Text('Both')),
                      ],
                      selected: {settings.lyricsLanguage},
                      showSelectedIcon: false,
                      onSelectionChanged: song.hasTranslation ? (v) => settings.setLyricsLanguage(v.first) : null,
                    ),
                  ),
                  if (!song.hasTranslation)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('No English translation for this song yet.',
                          style: TextStyle(fontSize: 12, color: muted)),
                    ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Text('Text size', style: TextStyle(fontSize: 13, color: muted, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text('${settings.lyricsTextScale}%', style: TextStyle(fontSize: 13, color: muted)),
                    ],
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Smaller',
                        icon: const Icon(Icons.text_decrease_rounded),
                        onPressed: settings.lyricsTextScale > 80
                            ? () => settings.setLyricsTextScale(settings.lyricsTextScale - 10)
                            : null,
                      ),
                      Expanded(
                        child: Slider(
                          value: settings.lyricsTextScale.toDouble(),
                          min: 80,
                          max: 160,
                          divisions: 8,
                          activeColor: _nupeGreen,
                          label: '${settings.lyricsTextScale}%',
                          onChanged: (v) => settings.setLyricsTextScale(v.round()),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Bigger',
                        icon: const Icon(Icons.text_increase_rounded),
                        onPressed: settings.lyricsTextScale < 160
                            ? () => settings.setLyricsTextScale(settings.lyricsTextScale + 10)
                            : null,
                      ),
                    ],
                  ),
                  Center(
                    child: Text('Ezhi Nupe · Sample lyric',
                        style: TextStyle(
                            fontSize: 17 * settings.lyricsTextScale / 100, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

/// Full-screen karaoke lyrics with play/pause, progress and settings.
class LyricsScreen extends StatelessWidget {
  const LyricsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerController>();
    final settings = context.watch<SettingsController>();
    final song = player.currentSong;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF03040B) : const Color(0xFFFAF7F1);
    final text = isDark ? Colors.white : const Color(0xFF17140D);
    final muted = isDark ? Colors.white54 : const Color(0xFF6F6656);

    if (song == null) {
      return Scaffold(backgroundColor: bg, appBar: AppBar(), body: Center(child: Text('No active playback', style: TextStyle(color: muted))));
    }
    final dur = player.duration.inMilliseconds > 0 ? player.duration : Duration(milliseconds: song.duration);
    final pos = player.position > dur ? dur : player.position;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: text, size: 30),
          tooltip: 'Close lyrics',
          onPressed: () => Navigator.of(context).pop(),
        ),
        centerTitle: true,
        title: Column(
          children: [
            Text(song.title,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: text, fontSize: 16, fontWeight: FontWeight.w800)),
            Text(song.artist,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: muted, fontSize: 12.5)),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.text_fields_rounded, color: text),
            tooltip: 'Lyrics settings',
            onPressed: () => showLyricsSettingsSheet(context, song),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ShaderMask(
                shaderCallback: (rect) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
                  stops: [0.0, 0.1, 0.88, 1.0],
                ).createShader(rect),
                blendMode: BlendMode.dstIn,
                child: LyricsView(
                  song: song,
                  position: player.position,
                  onSeek: player.seek,
                  isDark: isDark,
                  textScale: settings.lyricsTextScale / 100,
                  language: song.hasTranslation ? settings.lyricsLanguage : 'nupe',
                  large: true,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: [
                  Text(_fmt(pos), style: TextStyle(color: muted, fontSize: 12, fontFeatures: const [FontFeature.tabularFigures()])),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                        overlayShape: SliderComponentShape.noOverlay,
                      ),
                      child: Slider(
                        value: pos.inMilliseconds.toDouble().clamp(0, dur.inMilliseconds.toDouble().clamp(1, double.infinity)),
                        max: dur.inMilliseconds.toDouble().clamp(1, double.infinity),
                        activeColor: _nupeGreen,
                        inactiveColor: text.withValues(alpha: 0.12),
                        onChanged: (v) => player.seek(Duration(milliseconds: v.round())),
                      ),
                    ),
                  ),
                  Text(_fmt(dur), style: TextStyle(color: muted, fontSize: 12, fontFeatures: const [FontFeature.tabularFigures()])),
                  const SizedBox(width: 10),
                  Material(
                    color: isDark ? Colors.white : _nupeBlue,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: player.isPlaying ? 'Pause' : 'Play',
                      icon: Icon(player.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          color: isDark ? Colors.black : Colors.white),
                      onPressed: () => player.isPlaying ? player.pause() : player.resume(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}
