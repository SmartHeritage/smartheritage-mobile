import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/navigation_models.dart';
import 'package:smartheritage/data/navigation_repository.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/navigation_controller.dart';

import 'support/navigation_fixtures.dart';

void main() {
  late NavBackend backend;

  NavigationController controller({
    String artifactId = navArtifact,
    String? fallbackArea,
  }) {
    final api = backend.api();
    return NavigationController(
      attractionId: navAttr,
      artifactId: artifactId,
      tourismAreaId: fallbackArea,
      repository: NavigationRepository(api: api),
      mapLoader: ArtifactRepository(api: api).fetchAttractionMap,
    );
  }

  Map<String, dynamic> body(http.Request r) =>
      jsonDecode(r.body) as Map<String, dynamic>;

  group('tải đồ thị', () {
    test('200: graphAvailable, đúng endpoint, có thể chọn điểm bắt đầu',
        () async {
      backend = NavBackend(navHappy());
      final nav = controller();
      final seen = <NavigationStatus>[];
      nav.addListener(() => seen.add(nav.status));
      await nav.load();
      expect(seen.first, NavigationStatus.loading);
      expect(nav.status, NavigationStatus.graphAvailable);
      expect(nav.canPickStart, isTrue);
      expect(nav.tourismAreaId, navArea);
      expect(backend.graphCalls().single.method, 'GET');
      expect(backend.graphCalls().single.url.path,
          '/api/v1/attractions/$navAttr/navigation');
    });

    test('hiện vật chưa được neo → destinationUnavailable, không gọi route',
        () async {
      backend = NavBackend(navHappy());
      final nav = controller(artifactId: navUnanchoredArtifact);
      await nav.load();
      expect(nav.status, NavigationStatus.destinationUnavailable);
      expect(nav.canPickStart, isFalse);
      await nav.requestRoute(const NavigationStart.entrance('n-entry'));
      expect(backend.routeCalls(), isEmpty);
    });

    test('401 → authRequired', () async {
      backend = NavBackend((req) => req.url.path.endsWith('/map')
          ? navJson(navMapJson())
          : navJson({'status': 401, 'message': 'Unauthorized'}, 401));
      final nav = controller();
      await nav.load();
      expect(nav.status, NavigationStatus.authRequired);
    });

    test('403 SITE_PASS_REQUIRED → sitePassRequired, khu lấy từ /map',
        () async {
      backend = NavBackend((req) => req.url.path.endsWith('/map')
          ? navJson(navMapJson())
          : navError(403, 'SITE_PASS_REQUIRED'));
      // Khu trong danh mục máy (sai/cũ) không được thắng dữ liệu backend.
      final nav = controller(fallbackArea: 'stale-area');
      await nav.load();
      expect(nav.status, NavigationStatus.sitePassRequired);
      expect(nav.errorCode, 'SITE_PASS_REQUIRED');
      expect(nav.tourismAreaId, navArea);
    });

    test('403 không mã (lỗi lạ) không bị hiểu thành cần vé', () async {
      backend = NavBackend((req) => req.url.path.endsWith('/map')
          ? navJson(navMapJson())
          : navJson({'status': 403, 'message': 'Forbidden'}, 403));
      final nav = controller();
      await nav.load();
      expect(nav.status, NavigationStatus.graphUnavailable);
    });

    test('404 INDOOR_NAVIGATION_UNAVAILABLE → graphUnavailable', () async {
      backend = NavBackend((req) => req.url.path.endsWith('/map')
          ? navJson(navMapJson())
          : navError(404, 'INDOOR_NAVIGATION_UNAVAILABLE'));
      final nav = controller();
      await nav.load();
      expect(nav.status, NavigationStatus.graphUnavailable);
      expect(nav.canPickStart, isFalse);
    });

    test('503 INDOOR_GRAPH_UNAVAILABLE → graphUnavailable; thử lại được',
        () async {
      var fail = true;
      backend = NavBackend((req) {
        if (fail && req.url.path.endsWith('/navigation')) {
          return navError(503, 'INDOOR_GRAPH_UNAVAILABLE');
        }
        return navHappy()(req);
      });
      final nav = controller();
      await nav.load();
      expect(nav.status, NavigationStatus.graphUnavailable);
      fail = false;
      await nav.retry();
      expect(nav.status, NavigationStatus.graphAvailable);
    });

    test('mất mạng → networkError, retry tải lại thành công', () async {
      var offline = true;
      backend = NavBackend((req) {
        if (offline) throw const SocketException('offline');
        return navHappy()(req);
      });
      final nav = controller();
      await nav.load();
      expect(nav.status, NavigationStatus.networkError);
      offline = false;
      await nav.retry();
      expect(nav.status, NavigationStatus.graphAvailable);
    });

    test('500 lạ → networkError (thử lại được)', () async {
      backend = NavBackend((req) => req.url.path.endsWith('/map')
          ? navJson(navMapJson())
          : navJson({'status': 500, 'message': 'boom'}, 500));
      final nav = controller();
      await nav.load();
      expect(nav.status, NavigationStatus.networkError);
    });

    test('/map không có ảnh sơ đồ → graphUnavailable, không gọi đồ thị',
        () async {
      backend = NavBackend(navHappy(
        map: navMapJson(floorPlanUrl: null, planKey: null),
      ));
      final nav = controller();
      await nav.load();
      expect(nav.status, NavigationStatus.graphUnavailable);
      expect(backend.graphCalls(), isEmpty);
    });

    test('planKey của /map khác của đồ thị → planMismatch', () async {
      backend = NavBackend(navHappy(map: navMapJson(planKey: 'plan-v0.png')));
      final nav = controller();
      await nav.load();
      expect(nav.status, NavigationStatus.planMismatch);
      expect(nav.canPickStart, isFalse);
    });

    test('đồ thị của điểm tham quan khác → planMismatch', () async {
      backend = NavBackend(navHappy(
        graph: navGraphJson(attractionId: navOtherAttr),
      ));
      final nav = controller();
      await nav.load();
      expect(nav.status, NavigationStatus.planMismatch);
    });

    test('200 sai định dạng → graphUnavailable (không đoán đồ thị)', () async {
      backend = NavBackend(navHappy(graph: navGraphJson()..['nodes'] = 'x'));
      final nav = controller();
      await nav.load();
      expect(nav.status, NavigationStatus.graphUnavailable);
      expect(nav.graph, isNull);
    });
  });

  group('tính tuyến', () {
    setUp(() => backend = NavBackend(navHappy()));

    test('lối vào: body đúng, routeAvailable, vẽ được', () async {
      final nav = controller();
      await nav.load();
      await nav.requestRoute(const NavigationStart.entrance('n-entry'));
      expect(nav.status, NavigationStatus.routeAvailable);
      expect(nav.canDrawRoute, isTrue);
      final call = backend.routeCalls().single;
      expect(call.method, 'POST');
      expect(body(call), {
        'tourismAreaId': navArea,
        'destinationArtifactId': navArtifact,
        'start': {'type': 'ENTRANCE', 'id': 'n-entry'},
      });
      expect(nav.route!.nodes.map((n) => n.id), ['n-entry', 'n-mid', 'n-dest']);
    });

    test('chọn tay trên sơ đồ: start NODE', () async {
      final nav = controller();
      await nav.load();
      await nav.requestRoute(const NavigationStart.node('n-mid'));
      expect(body(backend.routeCalls().single)['start'],
          {'type': 'NODE', 'id': 'n-mid'});
    });

    test('mốc beacon của đồ thị: start BEACON với UUID registry (chữ thường)',
        () async {
      final nav = controller();
      await nav.load();
      await nav.requestRoute(NavigationStart.beacon(navBeacon.toUpperCase()));
      expect(body(backend.routeCalls().single)['start'],
          {'type': 'BEACON', 'id': navBeacon});
      expect(nav.status, NavigationStatus.routeAvailable);
    });

    test('beacon của điểm tham quan khác bị loại tại app, không gửi lên',
        () async {
      final nav = controller();
      await nav.load();
      await nav.requestRoute(const NavigationStart.beacon(navForeignBeacon));
      expect(nav.status, NavigationStatus.invalidCheckpoint);
      expect(backend.routeCalls(), isEmpty);
      // Lối vào/node lạ cũng vậy.
      await nav.requestRoute(const NavigationStart.entrance('n-mid'));
      expect(nav.status, NavigationStatus.invalidCheckpoint);
      await nav.requestRoute(const NavigationStart.node('ghost'));
      expect(nav.status, NavigationStatus.invalidCheckpoint);
      expect(backend.routeCalls(), isEmpty);
      // Vẫn chọn lại được.
      expect(nav.canPickStart, isTrue);
    });

    test('409 INDOOR_NO_ROUTE → noRoute, giữ đồ thị để chọn lại', () async {
      backend = NavBackend(navHappy(
        route: () => navError(409, 'INDOOR_NO_ROUTE'),
      ));
      final nav = controller();
      await nav.load();
      await nav.requestRoute(const NavigationStart.node('n-far'));
      expect(nav.status, NavigationStatus.noRoute);
      expect(nav.route, isNull);
      expect(nav.graph, isNotNull);
      expect(nav.canPickStart, isTrue);
      expect(nav.canDrawRoute, isFalse);
    });

    test('404 INDOOR_CHECKPOINT_UNAVAILABLE → invalidCheckpoint', () async {
      backend = NavBackend(navHappy(
        route: () => navError(404, 'INDOOR_CHECKPOINT_UNAVAILABLE'),
      ));
      final nav = controller();
      await nav.load();
      await nav.requestRoute(const NavigationStart.beacon(navBeacon));
      expect(nav.status, NavigationStatus.invalidCheckpoint);
    });

    test('409 ANCHOR_MISSING / 404 DESTINATION_UNAVAILABLE → '
        'destinationUnavailable', () async {
      for (final r in [
        () => navError(409, 'INDOOR_DESTINATION_ANCHOR_MISSING'),
        () => navError(404, 'INDOOR_DESTINATION_UNAVAILABLE'),
        () => navError(409, 'INDOOR_CROSS_ATTRACTION_UNSUPPORTED'),
        () => navError(403, 'INDOOR_AREA_MISMATCH'),
      ]) {
        backend = NavBackend(navHappy(route: r));
        final nav = controller();
        await nav.load();
        await nav.requestRoute(const NavigationStart.entrance('n-entry'));
        expect(nav.status, NavigationStatus.destinationUnavailable);
      }
    });

    test('409 GRAPH_STALE lúc tính tuyến → planMismatch, retry tải lại',
        () async {
      var stale = true;
      backend = NavBackend((req) {
        if (stale && req.url.path.endsWith('/routes')) {
          return navError(409, 'INDOOR_GRAPH_STALE');
        }
        return navHappy()(req);
      });
      final nav = controller();
      await nav.load();
      await nav.requestRoute(const NavigationStart.entrance('n-entry'));
      expect(nav.status, NavigationStatus.planMismatch);
      stale = false;
      final graphCallsBefore = backend.graphCalls().length;
      await nav.retry();
      expect(backend.graphCalls().length, graphCallsBefore + 1);
      expect(nav.status, NavigationStatus.graphAvailable);
    });

    test('403 SITE_PASS_REQUIRED lúc tính tuyến → sitePassRequired', () async {
      backend = NavBackend(navHappy(
        route: () => navError(403, 'SITE_PASS_REQUIRED'),
      ));
      final nav = controller();
      await nav.load();
      await nav.requestRoute(const NavigationStart.entrance('n-entry'));
      expect(nav.status, NavigationStatus.sitePassRequired);
      expect(nav.tourismAreaId, navArea);
    });

    test('mất mạng lúc tính tuyến → networkError; retry gửi lại đúng start',
        () async {
      var offline = true;
      backend = NavBackend((req) {
        if (offline && req.url.path.endsWith('/routes')) {
          throw http.ClientException('offline');
        }
        return navHappy()(req);
      });
      final nav = controller();
      await nav.load();
      await nav.requestRoute(const NavigationStart.node('n-mid'));
      expect(nav.status, NavigationStatus.networkError);
      offline = false;
      await nav.retry();
      expect(nav.status, NavigationStatus.routeAvailable);
      expect(body(backend.routeCalls().last)['start'],
          {'type': 'NODE', 'id': 'n-mid'});
    });

    test('tuyến có planKey khác sơ đồ → planMismatch, KHÔNG vẽ', () async {
      backend = NavBackend(navHappy(
        route: () => navJson(navRouteJson(planKey: 'plan-v2.png')),
      ));
      final nav = controller();
      await nav.load();
      await nav.requestRoute(const NavigationStart.entrance('n-entry'));
      expect(nav.status, NavigationStatus.planMismatch);
      expect(nav.canDrawRoute, isFalse);
    });

    test('tuyến của điểm tham quan khác → planMismatch, KHÔNG vẽ', () async {
      backend = NavBackend(navHappy(
        route: () => navJson(navRouteJson(attractionId: navOtherAttr)),
      ));
      final nav = controller();
      await nav.load();
      await nav.requestRoute(const NavigationStart.entrance('n-entry'));
      expect(nav.status, NavigationStatus.planMismatch);
      expect(nav.canDrawRoute, isFalse);
    });
  });

  test('statusForError: bảng mã lỗi backend', () {
    NavigationStatus s(int status, String? code, {bool route = true}) =>
        NavigationController.statusForError(
          ApiException('m', statusCode: status, detailCode: code),
          routePhase: route,
        );
    expect(s(400, 'INDOOR_INVALID_REQUEST'), NavigationStatus.graphUnavailable);
    expect(s(400, 'INDOOR_INVALID_START'), NavigationStatus.invalidCheckpoint);
    expect(s(404, 'INDOOR_INVALID_START'), NavigationStatus.invalidCheckpoint);
    expect(s(409, 'INDOOR_PLAN_VERSION_MISMATCH'), NavigationStatus.planMismatch);
    expect(s(409, 'INDOOR_PLAN_VERSION_MISMATCH', route: false),
        NavigationStatus.graphUnavailable);
    expect(s(403, 'INDOOR_AREA_MISMATCH', route: false),
        NavigationStatus.graphUnavailable);
    expect(s(401, null), NavigationStatus.authRequired);
    expect(
      NavigationController.statusForError(
        ApiException('m', isNetwork: true),
        routePhase: true,
      ),
      NavigationStatus.networkError,
    );
  });
}
