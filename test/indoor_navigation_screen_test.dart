import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/attraction.dart';
import 'package:smartheritage/data/crowd_repository.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/data/navigation_models.dart';
import 'package:smartheritage/data/navigation_repository.dart';
import 'package:smartheritage/data/ticket_repository.dart';
import 'package:smartheritage/screens/map/attraction_map_screen.dart';
import 'package:smartheritage/screens/map/floor_plan_screen.dart';
import 'package:smartheritage/screens/navigation/indoor_navigation_screen.dart';
import 'package:smartheritage/screens/navigation/plan_geometry.dart';
import 'package:smartheritage/screens/tickets/ticket_purchase_screen.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/state/beacon_scan_state.dart';
import 'package:smartheritage/state/navigation_controller.dart';
import 'package:smartheritage/theme/app_theme.dart';
import 'package:smartheritage/widgets/ticket_required_sheet.dart';

import 'support/navigation_fixtures.dart';

final _artifact = Artifact.fromJson({
  'id': navArtifact,
  'name': 'Ấn vàng',
  'attractionId': navAttr,
  'latitude': 21.03,
  'longitude': 105.84,
});

void main() {
  group('planToBox / nearestNodeId (thuần)', () {
    test('cùng phép đổi x*w, y*h cho mọi kích thước khung', () {
      expect(planToBox(0, 0, const Size(300, 200)), Offset.zero);
      expect(planToBox(1, 1, const Size(300, 200)), const Offset(300, 200));
      expect(planToBox(0.25, 0.5, const Size(300, 200)), const Offset(75, 100));
      // Khung gấp đôi (phóng to) → điểm cũng gấp đôi: tỉ lệ giữ nguyên.
      final small = planToBox(0.3, 0.7, const Size(400, 300));
      final big = planToBox(0.3, 0.7, const Size(800, 600));
      expect(big, small * 2);
      // Tuyến polyline dùng đúng phép đổi đó, theo thứ tự node.
      final route = NavigationRoute.fromJson(navRouteJson()).nodes;
      expect(
        NavigationRoutePainter.routePoints(route, const Size(100, 50)),
        [const Offset(10, 45), const Offset(50, 25), const Offset(90, 5)],
      );
    });

    test('chạm gần node nào thì chọn node đó; quá xa thì không chọn', () {
      final graph = NavigationGraph.fromJson(navGraphJson());
      const box = Size(400, 400);
      expect(nearestNodeId(graph.nodes, const Offset(205, 195), box), 'n-mid');
      expect(nearestNodeId(graph.nodes, const Offset(42, 358), box), 'n-entry');
      expect(nearestNodeId(graph.nodes, const Offset(120, 120), box), isNull);
      expect(nearestNodeId(graph.nodes, Offset.zero, Size.zero), isNull);
    });
  });

  group('IndoorNavigationScreen', () {
    late NavBackend backend;
    late ArtifactRepository originalCatalog;
    late TicketRepository originalTickets;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      originalCatalog = ArtifactRepository.instance;
      originalTickets = TicketRepository.instance;
      BeaconScanController.instance.stopScan();
    });

    tearDown(() {
      ArtifactRepository.instance = originalCatalog;
      TicketRepository.instance = originalTickets;
      AuthController.instance.resetForTest();
      BeaconScanController.instance.stopScan();
    });

    Future<NavigationController> pumpScreen(
      WidgetTester tester,
      http.Response Function(http.Request) handler,
    ) async {
      tester.view.physicalSize = const Size(800 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      backend = NavBackend(handler);
      final api = backend.api();
      final nav = NavigationController(
        attractionId: navAttr,
        artifactId: navArtifact,
        repository: NavigationRepository(api: api),
        mapLoader: ArtifactRepository(api: api).fetchAttractionMap,
      );
      addTearDown(nav.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: IndoorNavigationScreen(
            artifact: _artifact,
            attractionId: navAttr,
            controller: nav,
            debugPlanAspectRatio: 2,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return nav;
    }

    testWidgets('chọn lối vào → vẽ tuyến + ghim đúng toạ độ trong khung sơ đồ',
        (tester) async {
      final nav = await pumpScreen(tester, navHappy());
      expect(nav.status, NavigationStatus.graphAvailable);
      expect(find.byKey(const ValueKey('indoor-nav-start')), findsNothing);
      expect(find.text('Chọn điểm bắt đầu'), findsOneWidget);

      await tester.tap(find.text('Lối vào 1'));
      await tester.pumpAndSettle();
      expect(nav.status, NavigationStatus.routeAvailable);

      final paint = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('indoor-nav-route-paint')),
      );
      final painter = paint.painter! as NavigationRoutePainter;
      expect(painter.route.map((n) => n.id), ['n-entry', 'n-mid', 'n-dest']);

      // Khung sơ đồ = CustomPaint phủ kín AspectRatio.
      final box = tester.getRect(
        find.byKey(const ValueKey('indoor-nav-route-paint')),
      );
      expect(box.width / box.height, closeTo(2, 0.01));
      Offset center(String key) =>
          tester.getCenter(find.byKey(ValueKey(key)));
      Offset expected(double x, double y) =>
          box.topLeft + planToBox(x, y, box.size);
      expect(center('indoor-nav-start'), offsetMoreOrLessEquals(expected(0.1, 0.9)));
      expect(center('indoor-nav-destination'),
          offsetMoreOrLessEquals(expected(0.9, 0.1)));
      expect(center('indoor-nav-checkpoint-n-mid'),
          offsetMoreOrLessEquals(expected(0.5, 0.5)));
      // Ghim hiện vật theo mapX/mapY của /map.
      expect(center('indoor-nav-artifact'),
          offsetMoreOrLessEquals(expected(0.92, 0.08)));
      expect(find.text('Tuyến qua 3 điểm · 1 mốc beacon'), findsOneWidget);
    });

    testWidgets('chọn tay trên sơ đồ: chạm gần node → start NODE',
        (tester) async {
      final nav = await pumpScreen(tester, navHappy());
      await tester.tap(find.byKey(const ValueKey('indoor-nav-pick-on-plan')));
      await tester.pumpAndSettle();
      final box = tester.getRect(
        find.byKey(const ValueKey('indoor-nav-route-paint')),
      );
      await tester.tapAt(box.topLeft + planToBox(0.5, 0.5, box.size));
      await tester.pumpAndSettle();
      expect(nav.start, const NavigationStart.node('n-mid'));
      expect(backend.routeCalls(), hasLength(1));
    });

    testWidgets('planKey tuyến lệch → không vẽ gì, mời tải lại',
        (tester) async {
      await pumpScreen(
        tester,
        navHappy(route: () => navJson(navRouteJson(planKey: 'plan-v2.png'))),
      );
      await tester.tap(find.text('Lối vào 1'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('indoor-nav-route-paint')), findsNothing);
      expect(find.byKey(const ValueKey('indoor-nav-start')), findsNothing);
      expect(find.textContaining('Sơ đồ đã được cập nhật'), findsOneWidget);
      expect(find.text('Tải lại'), findsOneWidget);
    });

    testWidgets('hiện vật chưa neo → "Chưa có chỉ đường cho hiện vật này"',
        (tester) async {
      final graph = navGraphJson()
        ..['destinationByArtifactId'] = {navUnanchoredArtifact: 'n-dest'};
      await pumpScreen(tester, navHappy(graph: graph));
      expect(find.text('Chưa có chỉ đường cho hiện vật này.'), findsOneWidget);
      expect(find.text('Chọn điểm bắt đầu'), findsNothing);
    });

    testWidgets('409 không có lối đi → báo rõ, vẫn chọn lại được',
        (tester) async {
      await pumpScreen(
        tester,
        navHappy(route: () => navError(409, 'INDOOR_NO_ROUTE')),
      );
      await tester.tap(find.text('Lối vào 1'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Không tìm được lối đi'), findsOneWidget);
      expect(find.text('Lối vào 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('indoor-nav-start')), findsNothing);
    });

    testWidgets('403 SITE_PASS_REQUIRED → sheet mua vé đúng khu của điểm',
        (tester) async {
      AuthController.instance.setTestSession();
      ArtifactRepository.instance = ArtifactRepository(api: NavBackend(
        (_) => navJson(const []),
      ).api())
        ..setArtifactsForTest(
          [_artifact],
          attractions: const [
            Attraction(id: navAttr, name: 'Điện', tourismAreaId: navArea),
          ],
          areas: const [
            TourismArea(id: 'other-area', name: 'Khu khác'),
            TourismArea(id: navArea, name: 'Hoàng thành'),
          ],
        );
      TicketRepository.instance = TicketRepository(
        api: NavBackend((_) => navJson(const [])).api(),
      );
      TicketPurchaseScreen.openUrl = (_) async => true;

      await pumpScreen(tester, (req) => req.url.path.endsWith('/map')
          ? navJson(navMapJson())
          : navError(403, 'SITE_PASS_REQUIRED'));
      expect(find.byType(TicketRequiredSheet), findsOneWidget);
      // Câu riêng cho Chỉ đường (PO 05/12/2026), không dùng câu của luồng quét.
      expect(find.text('Chỉ đường cần gói đầy đủ'), findsOneWidget);
      expect(
        find.text('Mở khoá gói đầy đủ của địa điểm này để xem đường đi tới hiện vật trên sơ đồ.'),
        findsOneWidget,
      );
      expect(find.textContaining('khi quét'), findsNothing);
      await tester.tap(find.text('Mở khoá đầy đủ').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final purchase = tester.widget<TicketPurchaseScreen>(
        find.byType(TicketPurchaseScreen),
      );
      expect(purchase.area.id, navArea);
    });

    testWidgets('mất mạng → báo lỗi + Thử lại tải lại được', (tester) async {
      var offline = true;
      final nav = await pumpScreen(tester, (req) {
        if (offline) throw http.ClientException('offline');
        return navHappy()(req);
      });
      expect(nav.status, NavigationStatus.networkError);
      expect(find.textContaining('Không tải được chỉ đường'), findsOneWidget);
      offline = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(nav.status, NavigationStatus.graphAvailable);
    });

    testWidgets('quét beacon tắt: vẫn chọn tay được, có nút bật quét',
        (tester) async {
      await pumpScreen(tester, navHappy());
      expect(find.text('Bật quét'), findsOneWidget);
      expect(find.text('Lối vào 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('indoor-nav-pick-on-plan')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('indoor-nav-beacon-suggestion')),
          findsNothing);
    });
  });

  group('lối vào "Chỉ đường"', () {
    late ArtifactRepository originalCatalog;
    late CrowdRepository originalCrowd;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      originalCatalog = ArtifactRepository.instance;
      originalCrowd = CrowdRepository.instance;
      BeaconScanController.instance.stopScan();
      AuthController.instance.setTestSession();
    });

    tearDown(() {
      ArtifactRepository.instance = originalCatalog;
      CrowdRepository.instance = originalCrowd;
      AuthController.instance.resetForTest();
      BeaconScanController.instance.stopScan();
    });

    testWidgets('nút "Chỉ đường" ở thẻ hiện vật trên bản đồ mở màn chỉ đường',
        (tester) async {
      tester.view.physicalSize = const Size(800 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final backend = NavBackend((req) {
        final path = req.url.path;
        // Điểm ngoài trời: /map không có ảnh sơ đồ.
        if (path.endsWith('/$navAttr/map')) {
          return navJson(navMapJson(floorPlanUrl: null, planKey: null));
        }
        return navJson(const []);
      });
      final api = backend.api();
      ArtifactRepository.instance = ArtifactRepository(api: api)
        ..setArtifactsForTest(
          [_artifact],
          attractions: const [
            Attraction(id: navAttr, name: 'Điện', tourismAreaId: navArea),
          ],
        );
      CrowdRepository.instance = CrowdRepository(api: api);

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const AttractionMapScreen(
          attraction: Attraction(
            id: navAttr,
            name: 'Điện',
            tourismAreaId: navArea,
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ấn vàng'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Chỉ đường'));
      await tester.pumpAndSettle();
      expect(find.byType(IndoorNavigationScreen), findsOneWidget);
      expect(
        tester
            .widget<IndoorNavigationScreen>(find.byType(IndoorNavigationScreen))
            .attractionId,
        navAttr,
      );
      // Không có sơ đồ → báo rõ, không gọi đồ thị.
      expect(find.text('Điểm tham quan này chưa có chỉ đường trong nhà.'),
          findsOneWidget);
      expect(backend.graphCalls(), isEmpty);
    });

    testWidgets('sơ đồ tầng: /map không có floorPlanUrl → báo, không quay mãi',
        (tester) async {
      final backend = NavBackend((req) =>
          req.url.path.endsWith('/$navAttr/map')
              ? navJson(navMapJson(floorPlanUrl: null, planKey: null))
              : navJson(const []));
      ArtifactRepository.instance = ArtifactRepository(api: backend.api());
      await tester.pumpWidget(const MaterialApp(
        home: FloorPlanScreen(
          attraction: Attraction(id: navAttr, name: 'Điện', isIndoor: true),
        ),
      ));
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Điểm tham quan này chưa có sơ đồ tầng.'),
          findsOneWidget);
    });
  });
}
