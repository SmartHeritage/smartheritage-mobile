import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/l10n/l10n.dart';
import 'package:smartheritage/screens/home/home_screen.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/audio_player_state.dart';
import 'package:smartheritage/state/auth_state.dart';

import 'support/fake_audio_player.dart';

/// FE-R01-M4: catalog xoá `audioUrl` khi khách chưa có SitePass. App hỏi lại
/// `GET /artifacts/:id` (route có sẵn, cùng kiểm tra quyền) để nói "cần vé"
/// thay vì "chưa có bản thuyết minh".
const _id = '223c1215-e8de-4156-86db-9348e74456bd';

Artifact _silent() {
  final base = MockData.artifacts.first;
  return Artifact(
    id: _id,
    name: base.name,
    era: base.era,
    zone: base.zone,
    shortIntro: base.shortIntro,
    description: '',
    icon: base.icon,
    gradient: base.gradient,
    rating: base.rating,
    reviewCount: base.reviewCount,
    audioDuration: base.audioDuration,
    videoDuration: base.videoDuration,
    imageAsset: base.imageAsset,
  );
}

void main() {
  late List<String> calls;
  late AudioPlayerController audio;
  final original = ArtifactRepository.instance;

  void backend(int status) {
    ArtifactRepository.instance = ArtifactRepository(
      api: ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: MockClient((req) async {
          calls.add(req.url.path);
          return http.Response(
            status == 200 ? '{"id":"$_id"}' : '{"status":$status,"message":"x"}',
            status,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
    );
  }

  setUp(() {
    calls = [];
    audio = AudioPlayerController(player: FakeAudioPlayer());
    AuthController.instance.setTestSession();
  });

  tearDown(() {
    audio.close();
    AuthController.instance.resetForTest();
    ArtifactRepository.instance = original;
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('403 từ GET /artifacts/:id → báo cần vé (SitePass)', () async {
    backend(403);
    await audio.play(_silent());
    await settle();
    expect(calls, ['/api/v1/artifacts/$_id']);
    expect(audio.error, appStrings.audioSitePassRequired);
    expect(audio.isPlaying, isFalse);
  });

  test('đọc được (200) → vẫn là chưa có bản thuyết minh', () async {
    backend(200);
    await audio.play(_silent());
    await settle();
    expect(audio.error, appStrings.audioNoRecording);
  });

  test('chưa đăng nhập → không hỏi backend, giữ thông báo cũ', () async {
    AuthController.instance.resetForTest();
    backend(403);
    await audio.play(_silent());
    await settle();
    expect(calls, isEmpty);
    expect(audio.error, appStrings.audioNoRecording);
  });

  testWidgets('popup BLE: 403 → báo cần vé thay vì chưa có bản thu',
      (tester) async {
    backend(403);
    AudioPlayerController.instance = audio;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: BeaconDetectedSheet(artifact: _silent())),
    ));
    await tester.pumpAndSettle();
    expect(find.text(appStrings.audioSitePassRequired), findsOneWidget);
    expect(find.text('Hiện vật này chưa có bản thuyết minh'), findsNothing);
  });
}
