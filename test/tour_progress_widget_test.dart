import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smartheritage/config.dart';
import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/beacon_repository.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/data/news_repository.dart';
import 'package:smartheritage/data/qr_scan_repository.dart';
import 'package:smartheritage/data/review_repository.dart';
import 'package:smartheritage/data/ticket_repository.dart';
import 'package:smartheritage/data/tour_progress_repository.dart';
import 'package:smartheritage/l10n/l10n.dart';
import 'package:smartheritage/screens/artifact/artifact_detail_screen.dart';
import 'package:smartheritage/screens/home/home_screen.dart'
    show BeaconDetectedSheet;
import 'package:smartheritage/screens/home/home_screen_v2.dart';
import 'package:smartheritage/screens/profile/profile_screen.dart';
import 'package:smartheritage/screens/scan/qr_artifact_flow.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/services/ibeacon_scanner.dart';
import 'package:smartheritage/state/audio_player_state.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/state/beacon_scan_state.dart';
import 'package:smartheritage/state/language_state.dart';
import 'package:smartheritage/state/tour_progress_state.dart';
import 'package:smartheritage/state/visit_history_state.dart';
import 'package:smartheritage/theme/app_theme.dart';
import 'package:smartheritage/widgets/beacon_choice_sheet.dart';
import 'package:smartheritage/widgets/tour_progress_widgets.dart';

import 'support/fake_audio_player.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

HeardBeacon _heard(int minor) => HeardBeacon(
  identity: BeaconIdentity(
    proximityUuid: AppConfig.demoProximityUuid,
    major: 1,
    minor: minor,
  ),
  distanceMeters: 1.5,
  rssi: -60,
);

class _FakeBeaconSource implements BeaconSource {
  void Function(List<HeardBeacon>)? _onHeard;

  @override
  Future<String?> start(void Function(List<HeardBeacon>) onHeard) async {
    _onHeard = onHeard;
    return null;
  }

  @override
  Future<void> stop() async {}

  void emit(List<HeardBeacon> heard) => _onHeard?.call(heard);
}

class _StubProgressRepo extends TourProgressRepository {
  _StubProgressRepo(this.responder)
    : super(
        api: ApiClient(
          baseUrl: 'http://test.local/api/v1',
          httpClient: MockClient((_) async => _json(const {})),
        ),
      );

  TourProgress Function() responder;

  @override
  Future<TourProgress> fetchProgress({
    String? tourismAreaId,
    String? date,
    String? language,
  }) async {
    return responder();
  }
}

void main() {
  final scan = BeaconScanController.instance;
  final progress = TourProgressController.instance;
  late ArtifactRepository originalCatalog;
  late TicketRepository originalTickets;
  late NewsRepository originalNews;
  late QrScanRepository originalQr;
  late ReviewRepository originalReviews;
  late FakeAudioPlayer player;
  late AudioPlayerController audio;
  late _FakeBeaconSource source;
  late DateTime now;

  const idA = '00000000-0000-4000-8000-0000000000a1';
  const idB = '00000000-0000-4000-8000-0000000000b2';
  const idC = '00000000-0000-4000-8000-0000000000c3';
  const introA = 'https://cdn.example/a-intro.mp3';
  const detailA = 'https://cdn.example/a-detail.mp3';
  const introB = 'https://cdn.example/b-intro.mp3';
  const detailB = 'https://cdn.example/b-detail.mp3';

  final artifactA = Artifact.fromJson({
    'id': idA,
    'name': 'Trống đồng Ngọc Lũ',
    'era': 'Văn hóa Đông Sơn',
    'zone': 'Phòng Đông Sơn',
    'shortIntro': 'Bảo vật quốc gia.',
    'description': 'Mô tả chi tiết Trống đồng.',
    'audioUrl': detailA,
    'isHighlight': true,
  });

  final artifactB = Artifact.fromJson({
    'id': idB,
    'name': 'Ấn vàng triều Nguyễn',
    'era': 'Triều Nguyễn',
    'zone': 'Phòng Triều Nguyễn',
    'shortIntro': 'Bảo vật hoàng cung.',
    'description': 'Mô tả chi tiết Ấn vàng.',
    'audioUrl': detailB,
    'isHighlight': true,
  });

  final artifactC = Artifact.fromJson({
    'id': idC,
    'name': 'Tượng Phật A Di Đà',
    'era': 'Thời Lý',
    'zone': 'Phòng Phật giáo',
    'shortIntro': 'Tượng đá chùa Phật Tích.',
    'description': 'Mô tả chi tiết Tượng Phật.',
    'isHighlight': true,
  });

  TourProgress buildProgress({
    String? areaId = 'area-1',
    int total = 3,
    Set<String> visitedIds = const {},
  }) {
    final items = [
      TourHighlightItem(
        artifactId: idA,
        name: artifactA.name,
        attractionId: 'room-1',
        attractionName: 'Phòng Đông Sơn',
        visited: visitedIds.contains(idA),
      ),
      TourHighlightItem(
        artifactId: idB,
        name: artifactB.name,
        attractionId: 'room-2',
        attractionName: 'Phòng Triều Nguyễn',
        visited: visitedIds.contains(idB),
      ),
      TourHighlightItem(
        artifactId: idC,
        name: artifactC.name,
        attractionId: 'room-3',
        attractionName: 'Phòng Phật giáo',
        visited: visitedIds.contains(idC),
      ),
    ];
    // Đúng quy tắc hợp đồng 4.2: chưa xem trước, rồi theo name.
    items.sort((a, b) {
      if (a.visited != b.visited) return a.visited ? 1 : -1;
      return a.name.compareTo(b.name);
    });
    final highlightVisited = items.where((i) => i.visited).length;
    return TourProgress(
      tourismAreaId: areaId,
      tourismAreaName: areaId == null ? null : 'Bảo tàng Lịch sử',
      date: '2026-12-19',
      highlightTotal: areaId == null ? 0 : total,
      highlightVisited: areaId == null || total == 0 ? 0 : highlightVisited,
      highlights: areaId == null || total == 0 ? const [] : items,
      visitedArtifactIds: visitedIds.toList(),
    );
  }

  Widget buildApp(Widget home, {Locale locale = const Locale('vi')}) {
    return MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: home),
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    originalCatalog = ArtifactRepository.instance;
    originalTickets = TicketRepository.instance;
    originalNews = NewsRepository.instance;
    originalQr = QrScanRepository.instance;
    originalReviews = ReviewRepository.instance;

    scan.stopScan();
    progress.resetForTest();
    now = DateTime.parse('2026-12-19T10:00:00+07:00');
    scan.clockForTest = () => now;
    progress.clockForTest = () => now;

    source = _FakeBeaconSource();
    scan.sourceForTest = source;
    BeaconScanController.askToChoose = true;

    player = FakeAudioPlayer();
    audio = AudioPlayerController(player: player);
    AudioPlayerController.instance = audio;

    final quietApi = ApiClient(
      baseUrl: 'http://test.local/api/v1',
      httpClient: MockClient((req) async {
        if (req.url.path.endsWith('/$idA/media')) {
          return _json([
            {'type': 'INTRO_AUDIO', 'url': introA, 'isPrimary': true},
            {'type': 'DETAIL_AUDIO', 'url': detailA, 'isPrimary': true},
          ]);
        }
        if (req.url.path.endsWith('/$idB/media')) {
          return _json([
            {'type': 'INTRO_AUDIO', 'url': introB, 'isPrimary': true},
            {'type': 'DETAIL_AUDIO', 'url': detailB, 'isPrimary': true},
          ]);
        }
        return _json(const []);
      }),
    );

    ArtifactRepository.instance = ArtifactRepository(api: quietApi)
      ..setArtifactsForTest([artifactA, artifactB, artifactC]);
    NewsRepository.instance = NewsRepository(api: quietApi)
      ..setItemsForTest(const []);
    TicketRepository.instance = TicketRepository(api: quietApi);
    ReviewRepository.instance = ReviewRepository(api: quietApi);
    VisitHistoryController.instance.apiForTest = quietApi;

    BeaconRepository.instance = BeaconRepository(
      api: ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('/scans')) {
            return _json({'created': true}, 201);
          }
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return _json({
            'candidates': [
              for (final b in body['beacons'] as List)
                {
                  'resolved': true,
                  'beaconId': 'b-${b['minor']}',
                  'proximityUuid': AppConfig.demoProximityUuid,
                  'major': 1,
                  'minor': b['minor'],
                  'name': 'Sảnh Đông Sơn ${b['minor']}',
                  'artifactIds': switch (b['minor']) {
                    101 => [idA],
                    102 => [idB],
                    201 => [idA, idB],
                    _ => <String>[],
                  },
                },
            ],
          });
        }),
      ),
    );
  });

  tearDown(() {
    scan.stopScan();
    scan.sourceForTest = null;
    scan.resetClockForTest();
    progress.resetForTest();
    audio.close();
    AuthController.instance.resetForTest();
    ArtifactRepository.instance = originalCatalog;
    TicketRepository.instance = originalTickets;
    NewsRepository.instance = originalNews;
    QrScanRepository.instance = originalQr;
    ReviewRepository.instance = originalReviews;
  });

  group('M1 — Thẻ tiến độ và danh sách điểm nổi bật (T3, T9, T10)', () {
    testWidgets('ẩn hẳn khi chưa có địa điểm (tourismAreaId = null) hoặc highlightTotal = 0 (T3)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800 * 3, 1200 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      var currentProgress = buildProgress(areaId: null);
      progress.repositoryForTest = _StubProgressRepo(() => currentProgress);
      AuthController.instance.setTestSession(id: 'u-1');

      await tester.pumpWidget(buildApp(const HomeScreenV2()));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('tour-progress-card')), findsNothing);

      // Có địa điểm nhưng chưa có điểm nổi bật (highlightTotal = 0) → vẫn ẩn hẳn.
      currentProgress = buildProgress(areaId: 'area-1', total: 0);
      await progress.refreshNow();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('tour-progress-card')), findsNothing);

      // Có vé hôm nay ở địa điểm có 3 điểm nổi bật → hiện 0/3 (T3).
      currentProgress = buildProgress(areaId: 'area-1', total: 3);
      await progress.refreshNow();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('tour-progress-card')), findsOneWidget);
      expect(find.text('Bạn đã xem 0/3 điểm nổi bật'), findsOneWidget);
    });

    testWidgets(
      'bấm thẻ mở danh sách ✓/☆ kèm tên phòng; bấm dòng mở chi tiết KHÔNG tự phát (T9, T10)',
      (tester) async {
        tester.view.physicalSize = const Size(800 * 3, 1200 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        final visited = <String>{idA, idB};
        progress.repositoryForTest = _StubProgressRepo(
          () => buildProgress(visitedIds: visited),
        );
        AuthController.instance.setTestSession(id: 'u-1');

        await tester.pumpWidget(buildApp(const HomeScreenV2()));
        await tester.pumpAndSettle();

        expect(find.text('Bạn đã xem 2/3 điểm nổi bật'), findsOneWidget);

        // T9: Bấm thẻ tiến độ → sheet hiện A, B có ✓, C có ☆ và tên phòng.
        await tester.tap(find.byKey(const ValueKey('tour-progress-card')));
        await tester.pumpAndSettle();

        final sheet = find.byType(TourHighlightsSheet);
        expect(sheet, findsOneWidget);
        expect(
          find.descendant(of: sheet, matching: find.text('Phòng Đông Sơn')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sheet, matching: find.text('Phòng Triều Nguyễn')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sheet, matching: find.text('Phòng Phật giáo')),
          findsOneWidget,
        );
        expect(find.text('✓'), findsNWidgets(2));
        expect(find.text('☆'), findsOneWidget);

        // Bấm vào điểm nổi bật có audio (A) từ sheet → mở chi tiết nhưng KHÔNG tự phát.
        await tester.tap(find.byKey(ValueKey('highlight-item-$idA')));
        await tester.pumpAndSettle();

        expect(find.byType(ArtifactDetailScreen), findsOneWidget);
        expect(audio.isPlaying, isFalse);
        expect(player.lastUrl, isNull);

        Navigator.of(tester.element(find.byType(ArtifactDetailScreen))).pop();
        await tester.pumpAndSettle();

        // T10: Quét QR của C thành công → tiến độ lên 3/3 → đổi thành câu hoàn thành.
        QrScanRepository.instance = QrScanRepository(
          api: ApiClient(
            baseUrl: 'http://test.local/api/v1',
            httpClient: MockClient((_) async {
              visited.add(idC);
              return _json({
                'created': true,
                'artifactId': idC,
                'artifact': {
                  'id': idC,
                  'name': artifactC.name,
                  'isHighlight': true,
                },
              }, 201);
            }),
          ),
        );

        now = now.add(const Duration(seconds: 5));
        final homeContext = tester.element(find.byType(HomeScreenV2));
        await openArtifactFromQr(
          homeContext,
          'smartheritage://artifact/$idC',
        );
        await tester.pumpAndSettle();

        Navigator.of(tester.element(find.byType(ArtifactDetailScreen))).pop();
        await tester.pumpAndSettle();

        expect(progress.hasSeenToday(idC), isTrue);
        expect(find.text('Bạn đã xem hết các điểm nổi bật'), findsOneWidget);
      },
    );
  });

  group('M2 — Thẻ "Bạn đang ở gần…"', () {
    testWidgets('1 hiện vật và nhiều hiện vật; ẩn sau 60s hoặc khi tắt quét', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800 * 3, 1200 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      progress.repositoryForTest = _StubProgressRepo(
        () => buildProgress(areaId: null),
      );
      AuthController.instance.setTestSession(id: 'u-1');
      // Đánh dấu đã xem trước để nhịp phát hiện chỉ hiện banner nhẹ, tập trung test thẻ M2.
      await progress.markSeenToday(idA);
      await progress.markSeenToday(idB);

      await tester.pumpWidget(buildApp(const HomeScreenV2()));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('nearby-beacon-card')), findsNothing);

      await scan.startScan();
      source.emit([_heard(101)]);
      await tester.pumpAndSettle();

      // Ẩn banner quét lại để kiểm tra riêng thẻ "Bạn đang ở gần…".
      ScaffoldMessenger.of(
        tester.element(find.byType(HomeScreenV2)),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('nearby-beacon-card')), findsOneWidget);
      expect(find.text('Bạn đang ở gần Trống đồng Ngọc Lũ'), findsOneWidget);

      // Bấm thẻ 1 hiện vật → mở chi tiết, KHÔNG tự phát.
      await tester.tap(find.byKey(const ValueKey('nearby-beacon-card')));
      await tester.pumpAndSettle();
      expect(find.byType(ArtifactDetailScreen), findsOneWidget);
      expect(player.lastUrl, isNull);
      Navigator.of(tester.element(find.byType(ArtifactDetailScreen))).pop();
      await tester.pumpAndSettle();

      // Sang vùng beacon nhiều hiện vật (201) → đổi nội dung và bấm mở sheet chọn.
      source.emit([_heard(201)]);
      await tester.pumpAndSettle();
      ScaffoldMessenger.of(
        tester.element(find.byType(HomeScreenV2)),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();

      expect(
        find.text('Bạn đang ở khu vực Sảnh Đông Sơn 201 · 2 hiện vật'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('nearby-beacon-card')));
      await tester.pumpAndSettle();
      expect(find.byType(BeaconChoiceSheet), findsOneWidget);
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();

      // Cũ quá 60 giây (awayThreshold) → thẻ tự ẩn.
      now = now.add(const Duration(seconds: 61));
      await tester.pump(const Duration(seconds: 61));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('nearby-beacon-card')), findsNothing);

      scan.stopScan();
      await tester.pump();
    });
  });

  group('M3 — Quét lần đầu / quét lại (T4, T5, T6)', () {
    testWidgets(
      'lần đầu mở sheet & tự phát; bỏ qua rồi quay lại sau >5 phút chỉ hiện banner 6s, bấm Nghe lại luôn phát',
      (tester) async {
        tester.view.physicalSize = const Size(800 * 3, 1200 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        final visitedOnServer = <String>{};
        progress.repositoryForTest = _StubProgressRepo(
          () => buildProgress(visitedIds: visitedOnServer),
        );
        AuthController.instance.setTestSession(id: 'u-1');

        await tester.pumpWidget(buildApp(const HomeScreenV2()));
        await tester.pumpAndSettle();

        // T4: Tới gần điểm nổi bật A lần đầu → mở sheet + tự phát thuyết minh.
        visitedOnServer.add(idA);
        await scan.startScan();
        source.emit([_heard(101)]);
        await tester.pumpAndSettle();

        expect(find.byType(BeaconDetectedSheet), findsOneWidget);
        expect(player.lastUrl, introA);
        expect(progress.hasSeenToday(idA), isTrue);

        // Đủ 3s gộp → tiến độ tự cập nhật lên 1/3.
        now = now.add(const Duration(seconds: 3));
        await tester.pump(const Duration(seconds: 3));
        expect(find.text('Bạn đã xem 1/3 điểm nổi bật'), findsOneWidget);

        // Bấm "Để sau" (bỏ qua) và tắt tiếng đang phát.
        await tester.tap(find.text('Để sau'));
        await tester.pumpAndSettle();
        audio.close();
        player = FakeAudioPlayer();
        audio = AudioPlayerController(player: player);
        AudioPlayerController.instance = audio;

        // T6: Đứng rìa vùng sóng (mất tín hiệu 2 phút < 5 phút cooldown) → im lặng.
        now = now.add(const Duration(minutes: 2));
        source.emit([_heard(101)]);
        await tester.pumpAndSettle();
        expect(find.byType(BeaconDetectedSheet), findsNothing);
        expect(find.byKey(const ValueKey('beacon-rescan-banner')), findsNothing);

        // T5: Đi xa > 60 giây và chờ quá 5 phút rồi quay lại A → chỉ hiện banner,
        // KHÔNG mở sheet, KHÔNG tự phát âm thanh.
        await progress.setAutoplayEnabled(false); // tắt tự phát để chứng minh Nghe lại vẫn phát
        now = now.add(const Duration(minutes: 6));
        source.emit([_heard(101)]);
        await tester.pumpAndSettle();

        expect(find.byType(BeaconDetectedSheet), findsNothing);
        expect(player.lastUrl, isNull);
        expect(
          find.byKey(const ValueKey('beacon-rescan-banner')),
          findsOneWidget,
        );
        expect(find.text('Nghe lại'), findsOneWidget);

        // Banner tự ẩn sau 6 giây.
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        expect(find.text('Nghe lại'), findsNothing);

        // Quay lại lần nữa sau >5 phút và bấm "Nghe lại" → mở chi tiết + tự phát.
        now = now.add(const Duration(minutes: 6));
        source.emit([_heard(101)]);
        await tester.pumpAndSettle();
        expect(find.text('Nghe lại'), findsOneWidget);

        await tester.tap(find.text('Nghe lại'));
        await tester.pumpAndSettle();
        expect(find.byType(ArtifactDetailScreen), findsOneWidget);
        expect(player.lastUrl, detailA);

        audio.close();
        scan.stopScan();
        await tester.pump();
      },
    );

    testWidgets(
      'beacon nhiều hiện vật: chưa xem hết thì mở sheet chọn; xem hết rồi thì hiện banner "Xem"',
      (tester) async {
        tester.view.physicalSize = const Size(800 * 3, 1200 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        progress.repositoryForTest = _StubProgressRepo(
          () => buildProgress(areaId: null),
        );
        AuthController.instance.setTestSession(id: 'u-1');
        // Mới chỉ xem A, chưa xem B → chưa xem hết ứng viên của beacon 201.
        await progress.markSeenToday(idA);

        await tester.pumpWidget(buildApp(const HomeScreenV2()));
        await tester.pumpAndSettle();

        await scan.startScan();
        source.emit([_heard(201)]);
        await tester.pumpAndSettle();

        expect(find.byType(BeaconChoiceSheet), findsOneWidget);
        await tester.tap(find.text('Để sau'));
        await tester.pumpAndSettle();

        // Đánh dấu đã xem nốt B → quay lại sau >5 phút phải hiện banner "Xem".
        await progress.markSeenToday(idB);
        now = now.add(const Duration(minutes: 6));
        source.emit([_heard(201)]);
        await tester.pumpAndSettle();

        expect(find.byType(BeaconChoiceSheet), findsNothing);
        expect(
          find.byKey(const ValueKey('beacon-rescan-banner')),
          findsOneWidget,
        );
        expect(find.text('Xem'), findsOneWidget);

        await tester.tap(find.text('Xem'));
        await tester.pumpAndSettle();
        expect(find.byType(BeaconChoiceSheet), findsOneWidget);
        await tester.tap(find.text('Để sau'));
        await tester.pumpAndSettle();

        scan.stopScan();
        await tester.pump();
      },
    );
  });

  group('M4 & M5 — Công tắc tự phát trong Cài đặt và đa ngôn ngữ (T8)', () {
    testWidgets(
      'tắt công tắc trong Cài đặt thì sheet lần đầu mở nhưng không tự phát, bấm nút phát mới phát (T8)',
      (tester) async {
        tester.view.physicalSize = const Size(800 * 3, 1200 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        progress.repositoryForTest = _StubProgressRepo(
          () => buildProgress(areaId: null),
        );
        AuthController.instance.setTestSession(id: 'u-1');
        await progress.load();
        expect(progress.autoplayEnabled, isTrue);

        // Mở màn Cài đặt và tắt công tắc "Tự phát thuyết minh".
        await tester.pumpWidget(
          buildApp(
            const ProfileScreen(
              title: 'Cài đặt',
              showEditProfile: false,
              linkAbout: true,
              showAccountCard: false,
              showTickets: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final autoplaySwitch = find.byKey(
          const ValueKey('settings-autoplay-audio-switch'),
        );
        await tester.ensureVisible(autoplaySwitch);
        await tester.tap(autoplaySwitch);
        await tester.pumpAndSettle();

        expect(progress.autoplayEnabled, isFalse);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('tour.autoplay_audio_v1'), isFalse);

        // Sang Home V2, gặp hiện vật B lần đầu → sheet mở nhưng KHÔNG tự phát.
        await tester.pumpWidget(buildApp(const HomeScreenV2()));
        await tester.pumpAndSettle();

        await scan.startScan();
        source.emit([_heard(102)]);
        await tester.pumpAndSettle();

        expect(find.byType(BeaconDetectedSheet), findsOneWidget);
        expect(audio.isPlaying, isFalse);
        expect(player.lastUrl, isNull);

        // Nút phát vẫn hiện; khách tự bấm thì mới phát.
        final manualPlay = find.byKey(
          const ValueKey('beacon-manual-play-button'),
        );
        expect(manualPlay, findsOneWidget);
        await tester.tap(manualPlay);
        await tester.pumpAndSettle();

        expect(audio.isPlaying, isTrue);
        expect(player.lastUrl, introB);

        audio.close();
        scan.stopScan();
        await tester.pump();
      },
    );

    testWidgets('chuỗi hiển thị thẻ tiến độ đủ vi / en / ja (M5)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800 * 3, 1200 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      progress.repositoryForTest = _StubProgressRepo(
        () => buildProgress(visitedIds: {idA}),
      );
      AuthController.instance.setTestSession(id: 'u-1');
      LanguageController.instance.repositoryForTest =
          ArtifactRepository.instance;
      LanguageController.instance.newsForTest = NewsRepository.instance;

      await tester.pumpWidget(
        buildApp(const HomeScreenV2(), locale: const Locale('en')),
      );
      await tester.pumpAndSettle();
      expect(find.text("You've visited 1/3 highlights"), findsOneWidget);

      await tester.pumpWidget(
        buildApp(const HomeScreenV2(), locale: const Locale('ja')),
      );
      await tester.pumpAndSettle();
      expect(find.text('見どころを 1/3 件見学しました'), findsOneWidget);
    });
  });
}
