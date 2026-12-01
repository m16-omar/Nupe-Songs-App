import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/controllers/auth_controller.dart';
import 'package:music_player/controllers/player_controller.dart';
import 'package:music_player/models/song_model.dart';
import 'package:music_player/services/audio_service.dart';
import 'package:music_player/services/guest_play_limiter.dart';
import 'package:music_player/views/widgets/guest_limit_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records calls instead of using the platform player.
class _FakeAudio implements AudioService {
  final complete = StreamController<void>.broadcast(sync: true);
  final played = <String>[];
  var stops = 0;
  late bool Function() canResume;

  @override
  Stream<Duration> get onPositionChanged => const Stream.empty();
  @override
  Stream<Duration> get onDurationChanged => const Stream.empty();
  @override
  Stream<void> get onPlayerComplete => complete.stream;
  @override
  Future<void> init({VoidCallback? onSkipToNext, VoidCallback? onSkipToPrevious, bool Function()? canResume}) async {
    this.canResume = canResume!;
  }

  @override
  Future<void> play(String path) async => played.add(path);
  @override
  Future<void> stop() async => stops++;
  @override
  dynamic noSuchMethod(Invocation i) => i.isMethod && i.memberName != #updateMetadata ? Future<void>.value() : null;
}

final _songs = [
  for (var i = 1; i <= 7; i++)
    SongModel(id: '$i', title: 'S$i', artist: 'A', album: 'B', path: 'p$i', duration: 1000),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeAudio audio;
  late PlayerController player;
  late GuestPlayLimiter limiter;
  var signedIn = false;
  var blocked = 0;

  Future<void> start() async {
    audio = _FakeAudio();
    limiter = GuestPlayLimiter(isSignedIn: () => signedIn);
    await limiter.load();
    player = PlayerController(guestLimiter: limiter, audioService: audio)
      ..onGuestLimitReached = () => blocked++;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    signedIn = false;
    blocked = 0;
    await start();
  });

  void playFive() {
    for (var i = 0; i < 5; i++) {
      player.playSong(_songs[i], _songs);
    }
  }

  test('a guest plays 5 songs and the 6th is blocked', () {
    playFive();
    expect(audio.played.length, 5);
    expect(blocked, 0);
    player.playSong(_songs[5], _songs);
    player.next();
    player.previous();
    expect(audio.played.length, 5);
    expect(blocked, 3);
    expect(player.currentSong!.id, '5'); // the 5th song is left alone
    expect(player.isPlaying, isTrue);
  });

  test('pausing and resuming is free, also from the lock screen', () {
    playFive();
    player.pause();
    player.resume();
    expect(player.isPlaying, isTrue);
    expect(audio.canResume(), isTrue);
    expect(limiter.plays, 5);
  });

  test('playback stops when the last allowed song ends', () {
    playFive();
    audio.complete.add(null);
    expect(audio.played.length, 5);
    expect(audio.stops, 1);
    expect(blocked, 1);
    expect(audio.canResume(), isFalse);
  });

  test('replays in repeat-one mode count', () {
    player.setRepeatMode(RepeatMode.one);
    player.playSong(_songs[0], _songs);
    for (var i = 0; i < 8; i++) {
      audio.complete.add(null);
    }
    expect(audio.played.length, 5);
  });

  test('the count survives an app restart', () async {
    playFive();
    await Future<void>.delayed(Duration.zero);
    await start();
    player.playSong(_songs[0], _songs);
    expect(audio.played, isEmpty);
    expect(blocked, 1);
  });

  test('signed-in listeners are not limited', () {
    playFive();
    signedIn = true;
    for (var i = 0; i < 10; i++) {
      player.playSong(_songs[i % 7], _songs);
    }
    expect(audio.played.length, 15);
    expect(blocked, 0);
    expect(limiter.plays, 5);
  });

  testWidgets('the dialog opens once and leads to sign-in', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthController()),
        ChangeNotifierProvider.value(value: player),
      ],
      child: MaterialApp(home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })),
    ));
    unawaited(showGuestLimitDialog(ctx));
    unawaited(showGuestLimitDialog(ctx));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to keep listening'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to keep listening'), findsNothing);
    unawaited(showGuestLimitDialog(ctx));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in or sign up'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(audio.stops, 1);
    expect(find.text('Sign in to keep listening'), findsNothing);
  });
}
