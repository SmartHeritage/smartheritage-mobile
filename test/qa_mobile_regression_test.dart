import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartheritage/data/favorite_repository.dart';
import 'package:smartheritage/services/token_store.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/screens/auth/register_screen.dart';
import 'package:smartheritage/screens/home/home_screen.dart';
import 'package:smartheritage/screens/home/home_screen_v2.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/audio_player_state.dart';
import 'package:smartheritage/theme/app_theme.dart';
import 'support/fake_audio_player.dart';

Artifact item(String name, {String id = 'a'}) {
  final base = MockData.artifacts.first;
  return Artifact(
    id: id,
    name: name,
    era: base.era,
    zone: base.zone,
    shortIntro: base.shortIntro,
    description: base.description,
    icon: base.icon,
    gradient: base.gradient,
    rating: base.rating,
    reviewCount: base.reviewCount,
    audioDuration: base.audioDuration,
    videoDuration: base.videoDuration,
    imageAsset: base.imageAsset,
    audioUrl: 'http://h/uploads/audio/$id.mp3',
  );
}

void main() {
  final repo = ArtifactRepository.instance;
  tearDown(repo.resetForTest);

  test('DEF-24: localize HTTP 429 even with a raw gateway message', () async {
    final client = ApiClient(
      baseUrl: 'http://test.local/api/v1',
      httpClient: MockClient(
        (_) async => http.Response('{"message":"Too many requests"}', 429),
      ),
    );
    await expectLater(
      client.get('/artifacts'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 429)
            .having((e) => e.message, 'message', contains('thử lại')),
      ),
    );
  });

  test('DEF-24: show the server wait in seconds for HTTP 429', () async {
    for (final body in [
      '{"message":"Too many requests"}',
      '',
      '<html>Limit</html>',
    ]) {
      final client = ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: MockClient(
          (_) async => http.Response(body, 429, headers: {'Retry-After': '23'}),
        ),
      );
      await expectLater(
        client.get('/artifacts'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('23 giây'),
          ),
        ),
      );
    }
  });

  for (final home in [const HomeScreen(), const HomeScreenV2()]) {
    testWidgets('DEF-25: Vietnamese search on ${home.runtimeType}', (
      tester,
    ) async {
      repo.setArtifactsForTest([
        item('Súng Thần Công'),
        item('Trống đồng', id: 'b'),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: home),
        ),
      );
      for (final q in ['Sung', 'SÚNG', 'sung than cong', 'trong dong']) {
        await tester.enterText(find.byType(TextField), q);
        await tester.pumpAndSettle();
        expect(
          find.text(q == 'trong dong' ? 'Trống đồng' : 'Súng Thần Công'),
          findsOneWidget,
          reason: q,
        );
      }
    });
  }

  test('DEF-26: rename without restarting audio and stop on archive', () async {
    final player = FakeAudioPlayer();
    final audio = AudioPlayerController(player: player);
    addTearDown(audio.dispose);
    final old = item('Cũ');
    final other = item('Khác', id: 'b');
    repo.setArtifactsForTest([old, other]);
    await audio.playQueue([old, other], 0);
    player.emitPosition(const Duration(seconds: 30));
    repo.setArtifactsForTest([item('Mới')]);
    expect(audio.artifact?.name, 'Mới');
    expect(audio.hasNext, isFalse);
    expect(audio.position, const Duration(seconds: 30));
    expect(audio.isPlaying, isTrue);
    repo.setArtifactsForTest([]);
    expect(audio.artifact, isNull);
    expect(audio.isPlaying, isFalse);
    expect(audio.queue, isEmpty);
  });

  testWidgets('DEF-27: phone is marked as required', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const RegisterScreen()),
    );
    expect(find.text('Số điện thoại *'), findsOneWidget);
  });

  testWidgets('DEF-27: clear stale phone error when edited', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const RegisterScreen()),
    );
    final submit = find.byType(ElevatedButton);
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Số điện thoại không hợp lệ'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(2), '0900000000');
    await tester.pumpAndSettle();
    expect(find.text('Số điện thoại không hợp lệ'), findsNothing);
  });

  testWidgets('TC_MOB_07: valid form returns to the first route', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await TokenStore.instance.clear();
    final previousAuth = AuthController.instance;
    final previousFavorites = FavoriteRepository.instance;
    addTearDown(() async {
      AuthController.instance = previousAuth;
      FavoriteRepository.instance = previousFavorites;
      await TokenStore.instance.clear();
    });
    final calls = <String>[];
    final user = {
      'id': 'u1',
      'email': 'visitor@example.test',
      'fullName': 'Tester',
      'role': 'USER',
    };
    final api = ApiClient(
      baseUrl: 'http://test.local/api/v1',
      httpClient: MockClient((req) async {
        calls.add(req.url.path);
        Object data = user;
        if (req.url.path.endsWith('/favorites')) data = [];
        if (req.url.path.endsWith('/auth/login')) {
          data = {'accessToken': 'test', 'refreshToken': 'test', 'user': user};
        }
        if (req.method == 'PATCH') {
          data = {...user, ...jsonDecode(req.body) as Map};
        }
        return http.Response(
          jsonEncode(data),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    FavoriteRepository.instance = FavoriteRepository(api: api);
    AuthController.instance = AuthController(api: api);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
              ),
              child: const Text('First route'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('First route'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    final values = [
      'Tester',
      'visitor@example.test',
      '0900000000',
      'test-password',
    ];
    for (var i = 0; i < values.length; i++) {
      await tester.enterText(fields.at(i), values[i]);
    }
    for (final target in [find.byType(Checkbox), find.byType(ElevatedButton)]) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    expect(
      calls,
      containsAllInOrder(['/api/v1/auth/register', '/api/v1/auth/login']),
    );
    expect(AuthController.instance.isLoggedIn, isTrue);
    expect(find.text('First route'), findsOneWidget);
    expect(find.byType(RegisterScreen), findsNothing);
  });
}
