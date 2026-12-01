import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_player/controllers/auth_controller.dart';
import 'package:music_player/views/widgets/song_request_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AuthController auth;
  late List<Map<String, dynamic>> sent;
  late List<int> statuses; // answers to POST /song-requests, in order
  late bool offline;

  http.Client client() => MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/auth/me')) {
          return http.Response(jsonEncode({'id': 1, 'email': 'a@b.co', 'full_name': 'A B', 'username': 'ab'}), 200);
        }
        if (path.endsWith('/auth/token/refresh')) {
          return http.Response(jsonEncode({'access': 'new', 'refresh': 'r2'}), 200);
        }
        if (path.endsWith('/song-requests')) {
          if (offline) throw http.ClientException('offline');
          sent.add({...jsonDecode(request.body) as Map<String, dynamic>, 'auth': request.headers['Authorization']});
          return http.Response(jsonEncode({'detail': 'Enter the song title.'}), statuses.removeAt(0));
        }
        return http.Response('{}', 200);
      });

  Future<void> open(WidgetTester tester, {bool signedIn = true, String title = ''}) async {
    sent = [];
    offline = false;
    SharedPreferences.setMockInitialValues(
      signedIn ? {'auth_token': 'old', 'auth_refresh_token': 'r', 'auth_is_authenticated': true} : {},
    );
    auth = AuthController();
    if (signedIn) await http.runWithClient(() => auth.tryAutoLogin(), client);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSongRequestDialog(context, title: title),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester) async {
    await http.runWithClient(() async {
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
    }, client);
  }

  /// Ends the heartbeat timer before the test checks for pending timers.
  Future<void> close(WidgetTester tester) async {
    http.runWithClient(auth.logout, client);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  testWidgets('guests are asked to sign in', (tester) async {
    await open(tester, signedIn: false);
    expect(find.text('Sign in to request a song'), findsOneWidget);
    expect(find.text('Send request'), findsNothing);
  });

  testWidgets('sends the request, starting from what was searched', (tester) async {
    await open(tester, title: '  Eganzuma ');
    statuses = [201];
    await tester.enterText(find.widgetWithText(TextFormField, 'Artist (optional)'), ' Mahmud ');
    await send(tester);
    expect(sent.single['title'], 'Eganzuma');
    expect(sent.single['artist'], 'Mahmud');
    expect(sent.single['auth'], 'Bearer old');
    expect(find.text('Thanks! Your song request was sent'), findsOneWidget);
    expect(find.text('Send request'), findsNothing);
    await close(tester);
  });

  testWidgets('needs a title', (tester) async {
    await open(tester);
    await send(tester);
    expect(find.text('Enter the song title'), findsOneWidget);
    expect(sent, isEmpty);
    await close(tester);
  });

  testWidgets('renews an expired session and tries again', (tester) async {
    await open(tester, title: 'X');
    statuses = [401, 201];
    await send(tester);
    expect(sent.map((s) => s['auth']), ['Bearer old', 'Bearer new']);
    expect(find.text('Thanks! Your song request was sent'), findsOneWidget);
    await close(tester);
  });

  testWidgets('says when the song was already requested', (tester) async {
    await open(tester, title: 'X');
    statuses = [200];
    await send(tester);
    expect(find.text("You've already requested this song"), findsOneWidget);
    await close(tester);
  });

  testWidgets('keeps the form open when offline', (tester) async {
    await open(tester, title: 'X');
    offline = true;
    await send(tester);
    expect(find.textContaining("couldn't be sent"), findsOneWidget);
    expect(find.text('Send request'), findsOneWidget);
    await close(tester);
  });
}
