import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/beacon_repository.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/screens/artifact/artifact_detail_screen.dart';
import 'package:smartheritage/screens/home/home_screen.dart';
import 'package:smartheritage/screens/home/home_screen_v2.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/audio_player_state.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/state/beacon_scan_state.dart';
import 'package:smartheritage/widgets/app_sidebar.dart';
import 'package:smartheritage/widgets/mini_player_bar.dart';

import 'support/fake_audio_player.dart';

/// Giống bố cục MainShell: HomeScreen là body, mini-player ở bottom bar.
Widget _harness({Widget home = const HomeScreen()}) {
  return MaterialApp(
    home: Scaffold(
      drawer: const AppSidebar(),
      body: home,
      bottomNavigationBar: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [MiniPlayerBar()],
      ),
    ),
  );
}

/// Bật quét rồi đẩy thời gian qua mốc 4s để beacon mock phát hiện hiện vật.
Future<void> _triggerDetection(WidgetTester tester) async {
  BeaconScanController.instance.startScan();
  await _triggerDetectionTick(tester);
}

/// Chỉ đẩy thời gian, dùng khi quét đã được bật bằng cách khác (công tắc trong
/// sidebar chẳng hạn).
Future<void> _triggerDetectionTick(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

/// Dừng ngay trong test body: framework soát timer pending trước khi tearDown
/// chạy, mà beacon mock dùng Timer.
Future<void> _stopAll(WidgetTester tester) async {
  AudioPlayerController.instance.close();
  BeaconScanController.instance.stopScan();
  await tester.pump();
}

/// Bản sao của hiện vật mock, có thêm `audioUrl` như dữ liệu thật từ backend.
Artifact _withAudio(Artifact base, {String? id, String? audioUrl}) => Artifact(
      id: id ?? base.id,
      name: base.name,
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
      audioUrl: audioUrl,
    );

void main() {
  final scan = BeaconScanController.instance;
  late FakeAudioPlayer player;
  late AudioPlayerController audio;
  late ArtifactRepository originalRepository;
  late FutureOr<List<Map<String, Object>>> Function() media;

  /// Giống dữ liệu thật: chỉ MỘT hiện vật có bản thu, và nó nằm cuối danh
  /// sách — không phải vị trí mà beacon mock từng lấy cứng (index 1).
  const withAudioId = '00000000-0000-4000-8000-000000000051';
  const introUrl = 'https://test.local/uploads/audio/intro.mp3';
  const detailUrl = 'https://test.local/uploads/audio/detail.mp3';

  List<Map<String, Object>> audioMedia({bool withIntro = true}) => [
        {'type': 'DETAIL_AUDIO', 'isPrimary': true, 'url': detailUrl},
        if (withIntro) ...[
          {'type': 'INTRO_AUDIO', 'url': 'https://test.local/old-intro.mp3'},
          {'type': 'INTRO_AUDIO', 'isPrimary': true, 'url': introUrl},
        ],
      ];

  void seedRepository({required bool withAudio}) {
    ArtifactRepository.instance.setArtifactsForTest([
      for (final a in MockData.artifacts)
        if (a == MockData.artifacts.last && withAudio)
          _withAudio(a, id: withAudioId, audioUrl: detailUrl)
        else
          _withAudio(a),
    ]);
  }

  setUp(() {
    originalRepository = ArtifactRepository.instance;
    media = audioMedia;
    ArtifactRepository.instance = ArtifactRepository(
      api: ApiClient(
        baseUrl: 'https://test.local/api/v1',
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/$withAudioId/media')) {
            return http.Response(jsonEncode(await media()), 200);
          }
          return http.Response('{}', 200);
        }),
      ),
    );
    // Backend không trả lời → bộ quét rơi về chọn hiện vật trong danh mục,
    // đúng luồng các test này mô tả. Không để test phụ thuộc mạng thật.
    BeaconRepository.instance = BeaconRepository(
      api: ApiClient(
        httpClient: MockClient((_) async => http.Response('', 503)),
        baseUrl: 'http://test.local/api/v1',
      ),
    );
    scan.stopScan();
    player = FakeAudioPlayer();
    audio = AudioPlayerController(player: player);
    AudioPlayerController.instance = audio;
    seedRepository(withAudio: true);
    // Nghe thuyết minh phải đăng nhập — các test dưới mô tả khách đã đăng
    // nhập; trường hợp khách có test riêng.
    AuthController.instance.setTestSession();
  });

  tearDown(() {
    AuthController.instance.resetForTest();
    scan.stopScan();
    audio.close();
    ArtifactRepository.instance = originalRepository;
  });

  testWidgets('beacon phát hiện thì tự phát thuyết minh', (tester) async {
    await tester.pumpWidget(_harness());

    expect(audio.artifact, isNull);

    await _triggerDetection(tester);

    // Beacon phải chọn hiện vật CÓ bản thu, không lấy cứng index 1 nữa —
    // không thì luồng tự phát chẳng bao giờ chạy được.
    expect(audio.artifact?.id, withAudioId);
    expect(audio.isPlaying, isTrue);
    // Và phải thật sự mở file, không chỉ nhích thanh tiến trình như bản cũ.
    expect(player.lastUrl, introUrl);
    // Sheet beacon hiện kèm trạng thái đang phát.
    expect(find.text('Đang phát thuyết minh âm thanh'), findsOneWidget);

    await _stopAll(tester);
  });

  testWidgets('V2 phát giới thiệu trước, bấm Khám phá mới phát chi tiết',
      (tester) async {
    await tester.pumpWidget(_harness(home: const HomeScreenV2()));
    await _triggerDetection(tester);

    try {
      expect(player.lastUrl, introUrl);
      await tester.ensureVisible(find.text('Khám phá ngay'));
      await tester.tap(find.text('Khám phá ngay'));
      await tester.pumpAndSettle();

      expect(find.byType(ArtifactDetailScreen), findsOneWidget);
      expect(player.lastUrl, detailUrl);
    } finally {
      await _stopAll(tester);
    }
  });

  testWidgets('thiếu bản giới thiệu thì popup không phát bản chi tiết',
      (tester) async {
    media = () => audioMedia(withIntro: false);
    await tester.pumpWidget(_harness());
    await _triggerDetection(tester);

    try {
      expect(find.byType(BeaconDetectedSheet), findsOneWidget);
      expect(player.lastUrl, isNull);
    } finally {
      await _stopAll(tester);
    }
  });

  testWidgets('giới thiệu trả về sau khi khám phá không ghi đè bản chi tiết',
      (tester) async {
    final response = Completer<List<Map<String, Object>>>();
    media = () => response.future;
    await tester.pumpWidget(_harness());
    await _triggerDetection(tester);

    try {
      await tester.ensureVisible(find.text('Khám phá ngay'));
      await tester.tap(find.text('Khám phá ngay'));
      await tester.pumpAndSettle();
      expect(player.lastUrl, detailUrl);

      response.complete(audioMedia());
      await tester.pumpAndSettle();
      expect(player.lastUrl, detailUrl);
    } finally {
      await _stopAll(tester);
    }
  });

  testWidgets('khách chưa đăng nhập: không tự phát, sheet mời đăng nhập',
      (tester) async {
    AuthController.instance.resetForTest();
    await tester.pumpWidget(_harness());
    await _triggerDetection(tester);

    expect(audio.artifact, isNull);
    expect(player.lastUrl, isNull);
    expect(find.text('Đăng nhập để nghe thuyết minh'), findsOneWidget);
    expect(find.text('Đang phát thuyết minh âm thanh'), findsNothing);

    await _stopAll(tester);
  });

  testWidgets('tự phát không gây exception giữa lúc build', (tester) async {
    await tester.pumpWidget(_harness());
    await _triggerDetection(tester);

    expect(tester.takeException(), isNull);

    await _stopAll(tester);
  });

  testWidgets('nút tắt tiếng trong sheet đổi trạng thái', (tester) async {
    await tester.pumpWidget(_harness());
    await _triggerDetection(tester);

    await tester.ensureVisible(find.text('Tắt tiếng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tắt tiếng'));
    await tester.pumpAndSettle();

    expect(audio.isMuted, isTrue);
    expect(find.text('Thuyết minh đang tắt tiếng'), findsOneWidget);
    expect(find.text('Bật tiếng'), findsOneWidget);

    // Tắt tiếng không dừng phát, chỉ im lặng.
    expect(audio.isPlaying, isTrue);

    await tester.ensureVisible(find.text('Bật tiếng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bật tiếng'));
    await tester.pumpAndSettle();
    expect(audio.isMuted, isFalse);
    expect(find.text('Đang phát thuyết minh âm thanh'), findsOneWidget);

    await _stopAll(tester);
  });

  testWidgets('nút loa ở mini-player tắt/bật tiếng', (tester) async {
    await tester.pumpWidget(_harness());
    await _triggerDetection(tester);

    // Đóng sheet để thấy mini-player.
    await tester.ensureVisible(find.text('Để sau'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Để sau'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.volume_up_rounded));
    await tester.pumpAndSettle();

    expect(audio.isMuted, isTrue);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
    expect(find.text('Thuyết minh · đã tắt tiếng'), findsOneWidget);

    await _stopAll(tester);
  });

  testWidgets('bật quét từ sidebar: sheet hiện thì sidebar đã đóng',
      (tester) async {
    await tester.pumpWidget(_harness());

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.byType(AppSidebar), findsOneWidget);

    // Bật quét ngay trong sidebar — sidebar vẫn mở, đúng chủ ý.
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    expect(find.byType(AppSidebar), findsOneWidget);

    // Quá 4s → beacon phát hiện → sheet mở và sidebar phải tự đóng, không thì
    // sheet đè lên sidebar và đóng sheet xong vẫn thấy sidebar.
    await _triggerDetectionTick(tester);

    expect(find.byType(BeaconDetectedSheet), findsOneWidget);
    expect(find.byType(AppSidebar), findsNothing);

    await _stopAll(tester);
  });

  testWidgets('hiện vật chưa có bản thu: nói rõ, không giả vờ đang phát',
      (tester) async {
    seedRepository(withAudio: false);
    await tester.pumpWidget(_harness());

    await _triggerDetection(tester);

    // Sheet vẫn mở để khách đọc giới thiệu…
    expect(find.byType(BeaconDetectedSheet), findsOneWidget);
    // …nhưng không hứa suông là đang phát.
    expect(find.text('Hiện vật này chưa có bản thuyết minh'), findsOneWidget);
    expect(find.text('Đang phát thuyết minh âm thanh'), findsNothing);
    expect(player.lastUrl, isNull);
    expect(audio.isPlaying, isFalse);
    // Không có lựa chọn nào tốt hơn thì giữ hành vi demo cũ.
    expect(find.text(MockData.artifacts[1].name), findsWidgets);

    await _stopAll(tester);
  });

  testWidgets('trạng thái tắt tiếng giữ qua các hiện vật', (tester) async {
    await tester.pumpWidget(_harness());
    audio.isMuted = true;

    await _triggerDetection(tester);

    // Phát hiện mới vẫn im lặng, không tự bật tiếng lại.
    expect(audio.artifact?.id, withAudioId);
    expect(audio.isMuted, isTrue);
    expect(find.text('Thuyết minh đang tắt tiếng'), findsOneWidget);

    await _stopAll(tester);
  });
}
