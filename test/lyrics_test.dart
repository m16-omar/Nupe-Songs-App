import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/models/song_model.dart';
import 'package:music_player/views/widgets/lyrics_view.dart';

SongModel _song({String? lyrics, String? translation}) => SongModel(
      id: '1',
      title: 'Dabe Dabe',
      artist: 'Mahmud Mokwa',
      album: 'Emigun',
      path: 'https://example.com/a.mp3',
      duration: 160000,
      lyrics: lyrics,
      lyricsTranslation: translation,
    );

void main() {
  group('LyricsParser', () {
    test('parses LRC with different fraction lengths and no fraction', () {
      final r = LyricsParser.parse('[00:01.5] a\n[00:02.50] b\n[00:03.500] c\n[01:04] d');
      expect(r.synced, isTrue);
      expect(r.lines.map((l) => l.time!.inMilliseconds), [1500, 2500, 3500, 64000]);
      expect(r.lines.map((l) => l.text), ['a', 'b', 'c', 'd']);
    });

    test('expands multi-stamp lines, skips tags, sorts by time', () {
      final r = LyricsParser.parse('[ar:Someone]\n[ti:Song]\n[00:30.00][00:10.00] chorus\n[00:20.00] verse');
      expect(r.lines.map((l) => '${l.time!.inSeconds}:${l.text}'), ['10:chorus', '20:verse', '30:chorus']);
    });

    test('plain text is not synced and keeps order', () {
      final r = LyricsParser.parse('Line one\n\nLine two\r\nLine three');
      expect(r.synced, isFalse);
      expect(r.lines.map((l) => l.text), ['Line one', 'Line two', 'Line three']);
      expect(r.lines.every((l) => l.time == null), isTrue);
    });

    test('empty / null', () {
      expect(LyricsParser.parse(null).lines, isEmpty);
      expect(LyricsParser.parse('  \n ').lines, isEmpty);
    });
  });

  group('SongModel lyrics', () {
    test('matches synced translation by timestamp', () {
      final s = _song(
        lyrics: '[00:01.00] Dabe dabe\n[00:05.00] Egi Nupe',
        translation: '[00:05.10] Child of Nupe\n[00:01.00] Gently',
      );
      expect(s.hasSyncedLyrics, isTrue);
      expect(s.hasTranslation, isTrue);
      expect(s.parsedLyrics.map((l) => l.translation), ['Gently', 'Child of Nupe']);
    });

    test('timed lyrics never borrow a translation from another time', () {
      final s = _song(
        lyrics: '[00:00.00] (Intro)\n[00:04.00] Dabe dabe\n[00:20.00] (Instrumental)',
        translation: '[00:04.00] Gently',
      );
      expect(s.parsedLyrics.map((l) => l.translation), [null, 'Gently', null]);
    });

    test('matches plain translation by position', () {
      final s = _song(lyrics: '[00:01.00] A\n[00:02.00] B\n[00:03.00] C', translation: 'a\nb');
      expect(s.parsedLyrics.map((l) => l.translation), ['a', 'b', null]);
    });

    test('plain lyrics have zero times and are not synced', () {
      final s = _song(lyrics: 'One\nTwo');
      expect(s.hasSyncedLyrics, isFalse);
      expect(s.parsedLyrics.map((l) => l.time), [Duration.zero, Duration.zero]);
    });

    test('json round trip keeps the translation', () {
      final s = _song(lyrics: 'x', translation: 'y');
      expect(SongModel.fromJson(s.toJson()).lyricsTranslation, 'y');
      expect(SongModel.fromJson({...s.toJson(), 'lyricsTranslation': null, 'lyrics_translation': 'z'}).lyricsTranslation, 'z');
    });
  });

  test('activeLyricIndex', () {
    final lines = _song(lyrics: '[00:01.00] a\n[00:02.00] b\n[00:03.00] c').parsedLyrics;
    expect(activeLyricIndex(lines, Duration.zero), -1);
    expect(activeLyricIndex(lines, const Duration(milliseconds: 1000)), 0);
    expect(activeLyricIndex(lines, const Duration(milliseconds: 2500)), 1);
    expect(activeLyricIndex(lines, const Duration(seconds: 99)), 2);
  });

  group('LyricsView', () {
    Widget host(SongModel song, {Duration position = Duration.zero, String language = 'both', ValueChanged<Duration>? onSeek}) =>
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 500,
              child: LyricsView(
                song: song,
                position: position,
                onSeek: onSeek ?? (_) {},
                isDark: false,
                language: language,
              ),
            ),
          ),
        );

    testWidgets('tapping a synced line seeks to it', (tester) async {
      Duration? sought;
      final song = _song(lyrics: '[00:01.00] First\n[00:04.00] Second\n[00:09.00] Third');
      await tester.pumpWidget(host(song, onSeek: (d) => sought = d));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      expect(sought, const Duration(seconds: 4));
    });

    testWidgets('shows translation under each line in "both" and replaces it in "en"', (tester) async {
      final song = _song(lyrics: '[00:01.00] Dabe dabe', translation: '[00:01.00] Gently');
      await tester.pumpWidget(host(song, position: const Duration(seconds: 2)));
      await tester.pumpAndSettle();
      expect(find.text('Dabe dabe'), findsOneWidget);
      expect(find.text('Gently'), findsOneWidget);
      await tester.pumpWidget(host(song, position: const Duration(seconds: 2), language: 'en'));
      await tester.pumpAndSettle();
      expect(find.text('Dabe dabe'), findsNothing);
      expect(find.text('Gently'), findsOneWidget);
    });

    testWidgets('plain lyrics render as a readable page', (tester) async {
      await tester.pumpWidget(host(_song(lyrics: 'Just text\nMore text')));
      await tester.pumpAndSettle();
      expect(find.text('Lyrics (not time-synced)'), findsOneWidget);
      expect(find.text('More text'), findsOneWidget);
    });

    testWidgets('no lyrics message', (tester) async {
      await tester.pumpWidget(host(_song()));
      expect(find.text('Lyrics not available for this song yet.'), findsOneWidget);
    });
  });
}
