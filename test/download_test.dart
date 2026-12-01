import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_player/controllers/music_controller.dart';
import 'package:music_player/services/download_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _url = 'https://example.org/a.mp3';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // also blocks real network

  late Directory dir;
  var status = 200;
  var requests = 0;
  List<int> body = [];

  DownloadService service() => DownloadService(
        directory: () async => dir,
        client: () => MockClient((_) async {
          requests++;
          return http.Response.bytes(body, status);
        }),
      );
  List<File> files() => Directory('${dir.path}/downloads').listSync().whereType<File>().toList();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nupe_dl');
    status = 200;
    requests = 0;
    body = List.filled(1000, 7);
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => dir.delete(recursive: true));

  test('saves, finds after a restart, and removes', () async {
    final a = service();
    await a.save('1', _url);
    await a.save('1', _url);
    expect(requests, 1);
    expect(a.totalBytes, 1000);
    final b = service();
    await b.init();
    expect(File(b.pathFor('1', _url)!).readAsBytesSync(), body);
    expect(b.pathFor('1', _url), endsWith('.mp3'));
    expect(b.pathFor('2', _url), isNull);
    await b.remove('1');
    expect(b.pathFor('1', _url), isNull);
    expect(files(), isEmpty);
  });

  test('a failed download leaves nothing behind', () async {
    final s = service();
    status = 500;
    await expectLater(s.save('1', _url), throwsA(anything));
    status = 200;
    body = [];
    await expectLater(s.save('1', _url), throwsA(anything));
    expect(s.pathFor('1', _url), isNull);
    expect(files(), isEmpty);
  });

  test('replaced audio is downloaded again and the old copy removed', () async {
    final s = service();
    await s.save('1', _url);
    await s.save('11', _url);
    expect(s.pathFor('1', '$_url?v=2'), isNull);
    await s.save('1', '$_url?v=2');
    expect(files().length, 2); // song 11 is untouched
    await s.clear();
    expect(s.totalBytes, 0);
    expect(files(), isEmpty);
  });

  test('ids cannot escape the private folder', () async {
    final s = service();
    await s.save('../../x', _url);
    expect(files().length, 1);
  });

  test('interrupted downloads are cleaned up', () async {
    await Directory('${dir.path}/downloads').create();
    File('${dir.path}/downloads/1_a.mp3.part').writeAsBytesSync([1]);
    await service().init();
    expect(files(), isEmpty);
  });

  test('the controller only lists a song once its audio is saved', () async {
    SharedPreferences.setMockInitialValues({
      'music_downloaded_ids': jsonEncode(['2']),
      'music_catalog_cache': jsonEncode({
        'songs': [
          {'id': 1, 'title': 'A', 'artist': {'name': 'X'}, 'stream_url': _url},
          {'id': 2, 'title': 'B', 'artist': {'name': 'X'}, 'stream_url': 'https://example.org/b.mp3'},
        ],
        'albums': [], 'artists': [], 'genres': [], 'playlists': [],
      }),
    });
    final music = MusicController(downloads: service());
    await music.loadMusic();
    final song = music.songs.firstWhere((s) => s.id == '1');
    // Old-style download: still listed, streams until saved.
    expect(music.downloadedSongIds, ['2']);
    expect(music.localPathFor(music.songs.firstWhere((s) => s.id == '2')), isNull);

    status = 500;
    expect(await music.downloadSong('1'), isFalse);
    expect(music.downloadedSongIds, ['2']);
    status = 200;
    expect(await music.downloadSong('1'), isTrue);
    expect(music.downloadedSongIds, ['2', '1']);
    expect(music.localPathFor(song), isNotNull);
    expect(music.downloadedBytes, 1000);
    await music.deleteDownloadedSong('1');
    expect(music.localPathFor(song), isNull);
    expect(music.downloadedBytes, 0);
  });
}
