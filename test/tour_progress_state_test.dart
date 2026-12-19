import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/data/tour_progress_repository.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/state/tour_progress_state.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

class _FakeTourProgressRepository extends TourProgressRepository {
  _FakeTourProgressRepository(this.onFetch)
    : super(
        api: ApiClient(
          baseUrl: 'http://test.local/api/v1',
          httpClient: MockClient((_) async => _json(const {})),
        ),
      );

  final Future<TourProgress> Function(String? language) onFetch;
  int calls = 0;

  @override
  Future<TourProgress> fetchProgress({
    String? tourismAreaId,
    String? date,
    String? language,
  }) {
    calls++;
    return onFetch(language);
  }
}

TourProgress _sampleProgress({
  String? tourismAreaId = 'area-1',
  String? tourismAreaName = 'Bảo tàng Lịch sử',
  String date = '2026-12-19',
  int highlightTotal = 3,
  int highlightVisited = 1,
  List<String> visitedArtifactIds = const ['srv-1', 'srv-non-highlight'],
}) {
  return TourProgress(
    tourismAreaId: tourismAreaId,
    tourismAreaName: tourismAreaName,
    date: date,
    highlightTotal: highlightTotal,
    highlightVisited: highlightVisited,
    highlights: const [
      TourHighlightItem(
        artifactId: 'srv-2',
        name: 'Ấn vàng triều Nguyễn',
        attractionId: 'room-2',
        attractionName: 'Phòng Triều Nguyễn',
        visited: false,
      ),
      TourHighlightItem(
        artifactId: 'srv-1',
        name: 'Trống đồng Ngọc Lũ',
        imageUrl: 'https://cdn.example/trong-dong.jpg',
        attractionId: 'room-1',
        attractionName: 'Phòng Đông Sơn',
        floorId: 'floor-1',
        visited: true,
      ),
    ],
    visitedArtifactIds: visitedArtifactIds,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final controller = TourProgressController.instance;

  late DateTime now;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthController.instance.resetForTest();
    controller.resetForTest();
    // 2026-12-19 10:00 giờ VN (UTC+7 = 03:00 UTC).
    now = DateTime.utc(2026, 12, 19, 3, 0);
    controller.clockForTest = () => now;
  });

  tearDown(() {
    controller.resetForTest();
    AuthController.instance.resetForTest();
    ArtifactRepository.instance.resetForTest();
  });

  group('Artifact.isHighlight & TourProgressRepository', () {
    test('Artifact.fromJson đọc đúng trường isHighlight', () {
      final highlight = Artifact.fromJson({
        'id': 'a-1',
        'name': 'Trống đồng Ngọc Lũ',
        'isHighlight': true,
      });
      final normal = Artifact.fromJson({
        'id': 'a-2',
        'name': 'Bình gốm',
      });

      expect(highlight.isHighlight, isTrue);
      expect(normal.isHighlight, isFalse);
    });

    test('GET /visits/progress parse đủ trường hợp đồng 4.2', () async {
      Uri? capturedUri;
      final repo = TourProgressRepository(
        api: ApiClient(
          baseUrl: 'http://test.local/api/v1',
          httpClient: MockClient((req) async {
            capturedUri = req.url;
            return _json({
              'tourismAreaId': 'area-ls',
              'tourismAreaName': 'Bảo tàng Lịch sử',
              'date': '2026-12-19',
              'highlightTotal': 10,
              'highlightVisited': 3,
              'highlights': [
                {
                  'artifactId': 'art-1',
                  'name': 'Trống đồng Ngọc Lũ',
                  'imageUrl': '/uploads/images/trong.jpg',
                  'attractionId': 'attr-1',
                  'attractionName': 'Phòng Đông Sơn',
                  'floorId': 'fl-1',
                  'visited': true,
                  'visitedAt': '2026-12-19T09:12:44+07:00',
                },
                {
                  'artifactId': 'art-2',
                  'name': 'Tượng Phật',
                  'imageUrl': null,
                  'attractionId': 'attr-2',
                  'attractionName': 'Sân ngoài trời',
                  'floorId': null,
                  'visited': false,
                  'visitedAt': null,
                },
              ],
              'visitedArtifactIds': ['art-1', 'art-99'],
            });
          }),
        ),
      );

      final result = await repo.fetchProgress(
        tourismAreaId: 'area-ls',
        date: '2026-12-19',
        language: 'vi',
      );

      expect(capturedUri?.path, '/api/v1/visits/progress');
      expect(capturedUri?.queryParameters, {
        'tourismAreaId': 'area-ls',
        'date': '2026-12-19',
        'language': 'vi',
      });
      expect(result.isVisible, isTrue);
      expect(result.isCompleted, isFalse);
      expect(result.tourismAreaId, 'area-ls');
      expect(result.tourismAreaName, 'Bảo tàng Lịch sử');
      expect(result.date, '2026-12-19');
      expect(result.highlightTotal, 10);
      expect(result.highlightVisited, 3);
      expect(result.highlights, hasLength(2));
      expect(result.highlights.first.artifactId, 'art-1');
      expect(result.highlights.first.attractionName, 'Phòng Đông Sơn');
      expect(result.highlights.first.floorId, 'fl-1');
      expect(result.highlights.first.visited, isTrue);
      expect(result.highlights.first.visitedAt, isNotNull);
      expect(result.highlights.first.imageUrl, isNotNull);
      expect(result.highlights[1].visited, isFalse);
      expect(result.highlights[1].visitedAt, isNull);
      expect(result.visitedArtifactIds, ['art-1', 'art-99']);
    });

    test('GET /visits/progress khi tourismAreaId = null thì ẩn thẻ', () async {
      final repo = TourProgressRepository(
        api: ApiClient(
          baseUrl: 'http://test.local/api/v1',
          httpClient: MockClient((_) async {
            return _json({
              'tourismAreaId': null,
              'tourismAreaName': null,
              'date': '2026-12-19',
              'highlightTotal': 0,
              'highlightVisited': 0,
              'highlights': [],
              'visitedArtifactIds': [],
            });
          }),
        ),
      );

      final result = await repo.fetchProgress();
      expect(result.tourismAreaId, isNull);
      expect(result.isVisible, isFalse);
      expect(result.highlights, isEmpty);
      expect(result.visitedArtifactIds, isEmpty);
    });
  });

  group('TourProgressController — seenToday, ngày mới, tài khoản, gộp 3s', () {
    test('seenToday hợp nhất visitedArtifactIds từ server và cục bộ, giữ khi mở lại app (T7)', () async {
      final fakeRepo = _FakeTourProgressRepository(
        (_) async => _sampleProgress(
          visitedArtifactIds: const ['srv-1', 'srv-extra'],
        ),
      );
      controller.repositoryForTest = fakeRepo;
      AuthController.instance.setTestSession(id: 'user-1');

      await controller.load();
      await controller.refreshNow();
      await controller.markSeenToday('local-only-1');

      expect(
        controller.seenToday,
        equals({'srv-1', 'srv-extra', 'local-only-1'}),
      );
      expect(controller.hasSeenToday('srv-1'), isTrue);
      expect(controller.hasSeenToday('local-only-1'), isTrue);
      expect(controller.hasSeenToday('never-seen'), isFalse);

      // Mô phỏng tắt app mở lại cùng ngày giờ VN và cùng tài khoản (T7):
      // kể cả khi load() chạy trước khi phiên đăng nhập khôi phục xong.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('tour.seen_today.ids_v1'), ['local-only-1']);

      AuthController.instance.resetForTest();
      // Nạp lại bản SharedPreferences như phiên vừa lưu trước lúc tắt app.
      SharedPreferences.setMockInitialValues({
        'tour.seen_today.date_v1': '2026-12-19',
        'tour.seen_today.user_v1': 'user-1',
        'tour.seen_today.ids_v1': ['local-only-1'],
      });
      controller.resetForTest();
      controller.clockForTest = () => now;

      await controller.load();
      AuthController.instance.setTestSession(id: 'user-1');
      expect(controller.hasSeenToday('local-only-1'), isTrue);
    });

    test('sang ngày mới theo giờ Việt Nam (UTC+7) thì tự xóa seenToday', () async {
      // 2026-12-19 23:55 giờ VN = 2026-12-19 16:55 UTC.
      now = DateTime.utc(2026, 12, 19, 16, 55);
      final fakeRepo = _FakeTourProgressRepository(
        (_) async => _sampleProgress(
          date: '2026-12-19',
          visitedArtifactIds: const ['srv-1'],
        ),
      );
      controller.repositoryForTest = fakeRepo;
      AuthController.instance.setTestSession(id: 'user-1');

      await controller.load();
      await controller.refreshNow();
      await controller.markSeenToday('local-1');
      expect(controller.seenToday, {'srv-1', 'local-1'});

      // Sang 00:05 ngày 2026-12-20 giờ VN (= 2026-12-19 17:05 UTC: UTC vẫn ngày 19!).
      now = DateTime.utc(2026, 12, 19, 17, 5);

      expect(controller.seenToday, isEmpty);
      expect(controller.hasSeenToday('srv-1'), isFalse);
      expect(controller.hasSeenToday('local-1'), isFalse);
      expect(controller.progress, isNull);

      await pumpEventQueue();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('tour.seen_today.ids_v1'), isNull);
    });

    test('đổi tài khoản hoặc đăng xuất thì xóa seenToday của tài khoản trước', () async {
      final fakeRepo = _FakeTourProgressRepository(
        (_) async => _sampleProgress(visitedArtifactIds: const ['srv-u1']),
      );
      controller.repositoryForTest = fakeRepo;
      AuthController.instance.setTestSession(id: 'user-1');

      await controller.load();
      await controller.refreshNow();
      await controller.markSeenToday('local-u1');
      expect(controller.seenToday, {'srv-u1', 'local-u1'});

      // Đổi sang user-2 → dữ liệu user-1 bị xóa ngay.
      fakeRepo.calls = 0;
      controller.repositoryForTest = _FakeTourProgressRepository(
        (_) async => _sampleProgress(visitedArtifactIds: const []),
      );
      AuthController.instance.setTestSession(id: 'user-2');
      expect(controller.hasSeenToday('srv-u1'), isFalse);
      expect(controller.hasSeenToday('local-u1'), isFalse);

      await controller.markSeenToday('local-u2');
      expect(controller.seenToday, {'local-u2'});

      // Đăng xuất → xóa sạch cả bộ nhớ lẫn SharedPreferences.
      AuthController.instance.resetForTest();
      await pumpEventQueue();
      expect(controller.seenToday, isEmpty);
      expect(controller.progress, isNull);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('tour.seen_today.ids_v1'), isNull);
    });

    testWidgets('gộp các lời gọi lại trong cửa sổ 3 giây', (tester) async {
      final fakeRepo = _FakeTourProgressRepository(
        (_) async => _sampleProgress(),
      );
      controller.repositoryForTest = fakeRepo;
      AuthController.instance.setTestSession(id: 'user-1');

      // 3 lời gọi liên tiếp trong cùng nhịp đầu → gộp thành đúng 1 request mở đầu.
      controller.requestRefresh();
      controller.requestRefresh();
      controller.requestRefresh();
      await tester.pump();
      expect(fakeRepo.calls, 1);

      // Trong 3 giây kế tiếp, gọi thêm 4 lần ở 0.5s, 1.0s, 1.8s, 2.4s → chưa gọi thêm
      // ngay, và hết cửa sổ 3 giây chỉ gộp thành ĐÚNG 1 request bổ sung.
      now = now.add(const Duration(milliseconds: 500));
      controller.requestRefresh();
      await tester.pump(const Duration(milliseconds: 500));

      now = now.add(const Duration(milliseconds: 500));
      controller.requestRefresh();
      await tester.pump(const Duration(milliseconds: 800));

      now = now.add(const Duration(milliseconds: 800));
      controller.requestRefresh();
      await tester.pump(const Duration(milliseconds: 600));

      now = now.add(const Duration(milliseconds: 600));
      controller.requestRefresh();
      expect(fakeRepo.calls, 1);

      // Đủ 3 giây kể từ lần gọi đầu → đúng 1 lời gọi gộp được thực thi.
      now = now.add(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(fakeRepo.calls, 2);
    });

    testWidgets('app trở lại foreground (resumed) thì gọi lại progress', (
      tester,
    ) async {
      final fakeRepo = _FakeTourProgressRepository(
        (_) async => _sampleProgress(),
      );
      controller.repositoryForTest = fakeRepo;
      AuthController.instance.setTestSession(id: 'user-1');
      await controller.load();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      expect(fakeRepo.calls, 1);
    });
  });
}
