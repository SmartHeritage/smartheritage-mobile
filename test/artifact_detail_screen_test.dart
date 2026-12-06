import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/data/review_repository.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/screens/artifact/artifact_detail_screen.dart';
import 'package:smartheritage/screens/audio/audio_player_screen.dart';
import 'package:smartheritage/state/audio_player_state.dart';
import 'package:smartheritage/widgets/mini_player_bar.dart';

/// Dựng trang chi tiết cùng mini-player, giống bố cục thật ở [MainShell] —
/// mini-player phải có trong cây để tái hiện lỗi notify giữa lúc build.
Widget _harness(Artifact artifact, {int initialTabIndex = 0}) {
  return MaterialApp(
    home: Scaffold(
      body: ArtifactDetailScreen(
        artifact: artifact,
        initialTabIndex: initialTabIndex,
      ),
      bottomNavigationBar: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [MiniPlayerBar()],
      ),
    ),
  );
}

/// Ghi lại các đánh giá đã gửi, không đụng mạng.
late List<Map<String, dynamic>> submittedReviews;

void main() {
  // Kích thước logic của iPhone 17 Pro — nơi hàng era + zone từng tràn 3.6px.
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    submittedReviews = [];
    ReviewRepository.instance = ReviewRepository(
      api: ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: MockClient((req) async {
          if (req.method == 'POST') {
            submittedReviews.add(jsonDecode(req.body) as Map<String, dynamic>);
            return http.Response('{}', 201);
          }
          return http.Response('[]', 200);
        }),
      ),
    );
    // Gửi đánh giá yêu cầu đăng nhập; không có phiên thì nút chỉ mở màn đăng nhập.
    AuthController.instance.setTestSession();
  });

  tearDown(() {
    AuthController.instance.resetForTest();
    ReviewRepository.instance = ReviewRepository();
  });

  tearDown(() => AudioPlayerController.instance.close());

  testWidgets('hàng era + zone không tràn ở khổ máy hẹp', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness(MockData.artifacts.first));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  // Bản V2 hiện đủ niên đại (xuống dòng) thay vì cắt "…"; khối tên ghim phải
  // đo đủ cao để hàng cuối không chui xuống dưới thanh tab.
  for (final width in [402.0, 320.0]) {
    testWidgets('niên đại dài hiện đủ, không đè thanh tab (rộng $width)',
        (tester) async {
      tester.view.physicalSize = Size(width, 874);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final saved = ArtifactDetailScreen.fullMeta;
      ArtifactDetailScreen.fullMeta = true;
      addTearDown(() => ArtifactDetailScreen.fullMeta = saved);

      const era = 'Thế kỷ VII TCN đến thế kỷ I–II SCN';
      final artifact = _withEra(MockData.artifacts.first, era);
      await tester.pumpWidget(_harness(artifact));
      await tester.pump();

      expect(tester.takeException(), isNull);
      final paragraph = tester.renderObject<RenderParagraph>(find.text(era));
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(
        tester.getBottomLeft(find.text(artifact.zone)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(TabBar)).dy),
      );
    });
  }

  testWidgets('mở màn nghe thuyết minh không markNeedsBuild giữa lúc build',
      (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // AudioPlayerScreen gọi play() trong initState; mini-player phải có trong
    // cây để tái hiện lỗi notify giữa lúc build.
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AudioPlayerScreen(artifact: MockData.artifacts.first),
        bottomNavigationBar: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [MiniPlayerBar()],
        ),
      ),
    ));
    // Không dùng pumpAndSettle: ticker của audio là Timer.periodic, không đứng.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    expect(AudioPlayerController.instance.artifact?.id,
        MockData.artifacts.first.id);

    // Dừng ticker ngay trong test body, trước khi framework soát timer pending.
    AudioPlayerController.instance.close();
    await tester.pump();
  });

  testWidgets('hiện vật chưa có bản ngôn ngữ đang chọn thì báo rõ, không có nút nghe',
      (tester) async {
    final artifact = Artifact.fromJson({
      'id': 'uuid-ja',
      'name': 'Trống đồng Đông Sơn',
      'description': '',
      'language': {'requested': 'ja', 'resolved': null},
    });
    await tester.pumpWidget(_harness(artifact));
    await tester.pump();

    expect(find.text('Hiện vật này chưa có bản 日本語'), findsOneWidget);
    expect(find.text('Đổi ngôn ngữ'), findsOneWidget);
    expect(find.text('Nghe thuyết minh âm thanh'), findsNothing);
  });

  testWidgets('cuộn xuống thì tên hiện vật và thanh tab vẫn ghim, không bị che',
      (tester) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final artifact = MockData.artifacts.first;
    await tester.pumpWidget(_harness(artifact));
    await tester.pump();

    // Lúc đầu: dòng đầu tab Giới thiệu nằm dưới thanh tab, không bị đè.
    final tabBottom = tester.getBottomLeft(find.byType(TabBar)).dy;
    expect(
      tester.getTopLeft(find.text('Giới thiệu chung')).dy,
      greaterThanOrEqualTo(tabBottom),
    );

    await tester.drag(find.text('Giới thiệu chung'), const Offset(0, -600));
    await tester.pumpAndSettle();

    // Ảnh co lại hết; tên và tab vẫn trên màn, nằm dưới thanh trên (không bị che).
    final appBarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
    final nameTop = tester.getTopLeft(find.text(artifact.name)).dy;
    // Dưới hàng nút (toolbar cao kToolbarHeight; test không có thanh trạng thái).
    expect(nameTop, greaterThanOrEqualTo(kToolbarHeight));
    expect(
      tester.getTopLeft(find.byType(TabBar)).dy,
      greaterThan(nameTop),
    );
    expect(tester.getBottomLeft(find.byType(TabBar)).dy,
        lessThanOrEqualTo(appBarBottom + 1));
    await tester.tap(find.text('Hình ảnh'));
    await tester.pumpAndSettle();
  });

  testWidgets('tab Giới thiệu không còn nút đánh giá', (tester) async {
    await tester.pumpWidget(_harness(MockData.artifacts.first));
    await tester.pump();

    expect(find.text('Đánh giá & gửi phản hồi'), findsNothing);
    // Nhãn tab đã có, nhưng form chỉ build khi mở tab.
    expect(find.text('Đánh giá'), findsOneWidget);
    expect(find.text('Gửi phản hồi'), findsNothing);
  });

  testWidgets('tab Đánh giá hiện form phản hồi của hiện vật', (tester) async {
    await tester.pumpWidget(
      _harness(MockData.artifacts.first, initialTabIndex: 3),
    );
    await tester.pumpAndSettle();

    expect(find.text('Điều gì khiến bạn ấn tượng?'), findsOneWidget);
    expect(find.text('Gửi phản hồi'), findsOneWidget);
  });

  testWidgets('gửi phản hồi ở dạng tab thì không pop trang chi tiết',
      (tester) async {
    await tester.pumpWidget(
      _harness(MockData.artifacts.first, initialTabIndex: 3),
    );
    await tester.pumpAndSettle();

    // Form dài hơn viewport → phải cuộn tới trước khi tap, không thì tap trượt.
    // Và không pumpAndSettle khi chờ SnackBar: nó chờ luôn tới lúc SnackBar tự
    // tắt, khi đó không còn tìm thấy nữa.
    await tester.ensureVisible(find.text('Gửi phản hồi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gửi phản hồi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.text('Vui lòng chọn số sao đánh giá'), findsOneWidget);

    // Cho SnackBar này hết hạn 4s rồi tắt — ScaffoldMessenger xếp hàng, nếu còn
    // hiện thì SnackBar sau không lên. pumpAndSettle không đủ: 4s là Timer,
    // không phải animation nên nó trả về ngay khi SnackBar vẫn đang hiện.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Vui lòng chọn số sao đánh giá'), findsNothing);

    // Chọn 5 sao rồi gửi.
    await tester.ensureVisible(find.byIcon(Icons.star_outline_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.star_outline_rounded).last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gửi phản hồi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gửi phản hồi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));

    expect(find.text('Cảm ơn bạn! Phản hồi đã được gửi thành công.'),
        findsOneWidget);
    // Và lần này phản hồi thật sự được gửi đi, không chỉ hiện snackbar.
    expect(submittedReviews.single['rating'], 5);
    // Vẫn ở trang chi tiết, và form đã xoá để gửi tiếp được — dùng nhãn số sao
    // thay vì đếm icon star_rounded, vì title block cũng có một icon như vậy.
    expect(find.text('Điều gì khiến bạn ấn tượng?'), findsOneWidget);
    expect(find.text('Tuyệt vời'), findsNothing);
  });
}

/// Bản sao [source] với niên đại khác — Artifact không có copyWith.
Artifact _withEra(Artifact source, String era) => Artifact(
      id: source.id,
      name: source.name,
      era: era,
      zone: source.zone,
      shortIntro: source.shortIntro,
      description: source.description,
      icon: source.icon,
      gradient: source.gradient,
      rating: source.rating,
      reviewCount: source.reviewCount,
      audioDuration: source.audioDuration,
      videoDuration: source.videoDuration,
      imageAsset: source.imageAsset,
      detailImageAsset: source.detailImageAsset,
    );
