import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/screens/artifact/artifact_detail_screen.dart';
import 'package:smartheritage/widgets/artifact_video_player.dart';

Artifact _artifact({String? videoUrl}) => Artifact(
  id: 'video-test',
  name: 'Trống đồng Đông Sơn',
  era: 'Thế kỷ III TCN',
  zone: 'Sảnh chính',
  shortIntro: '',
  description: '',
  icon: Icons.museum,
  gradient: const [Color(0xFF7D1D17), Color(0xFF3A0D0A)],
  rating: 0,
  reviewCount: 0,
  audioDuration: '--:--',
  videoDuration: videoUrl == null ? '--:--' : '44:34',
  videoUrl: videoUrl,
);

/// Mở thẳng tab Video (thứ ba) của trang chi tiết.
Future<void> _openVideoTab(WidgetTester tester, Artifact artifact) async {
  // Cỡ iPhone, đủ cao để khung video (và hai thẻ giả của V1) nằm trong màn hình.
  tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: ArtifactDetailScreen(artifact: artifact, initialTabIndex: 2),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final defaultFactory = ArtifactVideoPlayer.createController;

  setUp(() => ArtifactDetailScreen.playVideo = true);
  tearDown(() {
    ArtifactDetailScreen.playVideo = true;
    ArtifactVideoPlayer.createController = defaultFactory;
  });

  testWidgets('V2: hiện vật chưa có video thì báo, không vẽ khung giả', (
    tester,
  ) async {
    await _openVideoTab(tester, _artifact());

    expect(find.text('Hiện vật này chưa có video.'), findsOneWidget);
    expect(
      find.text('Phim tư liệu: quá trình phát hiện và bảo tồn'),
      findsNothing,
    );
  });

  testWidgets('V2: có video thì hiện nút phát + thời lượng, chưa tải gì', (
    tester,
  ) async {
    var created = 0;
    ArtifactVideoPlayer.createController = (url) async {
      created++;
      throw StateError('không có plugin trong test');
    };
    await _openVideoTab(
      tester,
      _artifact(videoUrl: 'https://cdn.example.com/video.mp4'),
    );

    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.text('44:34'), findsOneWidget);
    // Mở trang không tự tải video (có thể cả trăm MB).
    expect(created, 0);
  });

  testWidgets('V2: phát lỗi thì báo + Thử lại tạo lại player', (tester) async {
    final urls = <String>[];
    ArtifactVideoPlayer.createController = (url) async {
      urls.add(url);
      throw StateError('không mở được');
    };
    await _openVideoTab(
      tester,
      _artifact(videoUrl: 'https://cdn.example.com/video.mp4'),
    );

    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();
    expect(
      find.text('Không phát được video. Kiểm tra mạng rồi thử lại.'),
      findsOneWidget,
    );
    expect(urls, ['https://cdn.example.com/video.mp4']);

    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(urls, hasLength(2));
  });

  testWidgets('V1 giữ khung giả cũ', (tester) async {
    ArtifactDetailScreen.playVideo = false;
    await _openVideoTab(
      tester,
      _artifact(videoUrl: 'https://cdn.example.com/video.mp4'),
    );

    expect(
      find.text('Phim tư liệu: quá trình phát hiện và bảo tồn'),
      findsOneWidget,
    );
    expect(find.byType(ArtifactVideoPlayer), findsNothing);
  });
}
