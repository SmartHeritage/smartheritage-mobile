import 'package:flutter_test/flutter_test.dart';
import 'package:smartheritage/data/attraction.dart';
import 'package:smartheritage/data/navigation_models.dart';
import 'package:smartheritage/data/navigation_repository.dart';
import 'package:smartheritage/services/api_client.dart';

import 'support/navigation_fixtures.dart';

Matcher _badField(String field) => throwsA(
  isA<NavigationFormatException>().having((e) => e.field, 'field', field),
);

void main() {
  group('NavigationGraph.fromJson', () {
    test('bình thường: đủ node, cạnh, lối vào, neo hiện vật/beacon', () {
      final g = NavigationGraph.fromJson(navGraphJson());
      expect(g.graphId, navGraphId);
      expect(g.planKey, navPlanKey);
      expect(g.nodes.map((n) => n.id), ['n-entry', 'n-mid', 'n-dest', 'n-far']);
      expect(g.edges, hasLength(2));
      expect(g.edges.first.weight, 1);
      expect(g.entryNodeIds, ['n-entry']);
      expect(g.destinationOf(navArtifact), 'n-dest');
      expect(g.destinationOf(navArtifact.toUpperCase()), 'n-dest');
      expect(g.destinationOf(navUnanchoredArtifact), isNull);
      expect(g.checkpointOf(navBeacon.toUpperCase()), 'n-mid');
      expect(g.checkpointOf(navForeignBeacon), isNull);
    });

    test('biên: toạ độ 0 và 1, không cạnh, không mốc beacon', () {
      final json = navGraphJson()
        ..['nodes'] = [
          {'id': 'a', 'x': 0, 'y': 1},
        ]
        ..['edges'] = []
        ..['entryNodeIds'] = ['a']
        ..['destinationByArtifactId'] = {navArtifact: 'a'}
        ..['checkpointByBeaconId'] = {};
      final g = NavigationGraph.fromJson(json);
      expect(g.nodes.single.x, 0);
      expect(g.nodes.single.y, 1);
      expect(g.edges, isEmpty);
      expect(g.checkpointByBeaconId, isEmpty);
    });

    test('hỏng: không phải object', () {
      expect(() => NavigationGraph.fromJson(null), _badField('graph'));
      expect(() => NavigationGraph.fromJson([1]), _badField('graph'));
    });

    test('hỏng: weightUnit khác COST (không được coi như mét)', () {
      expect(
        () => NavigationGraph.fromJson(navGraphJson()..['weightUnit'] = 'METER'),
        _badField('weightUnit'),
      );
    });

    test('hỏng: toạ độ ngoài 0..1 hoặc không phải số', () {
      final out = navGraphJson();
      (out['nodes'] as List)[1] = {'id': 'n-mid', 'x': 1.01, 'y': 0.5};
      expect(() => NavigationGraph.fromJson(out), _badField('nodes[1].x'));
      final str = navGraphJson();
      (str['nodes'] as List)[0] = {'id': 'n-entry', 'x': 0.1, 'y': '0.9'};
      expect(() => NavigationGraph.fromJson(str), _badField('nodes[0].y'));
    });

    test('hỏng: rỗng node, node trùng id, cạnh trỏ node lạ, trọng số âm', () {
      expect(
        () => NavigationGraph.fromJson(navGraphJson()..['nodes'] = []),
        _badField('nodes'),
      );
      final dup = navGraphJson();
      (dup['nodes'] as List).add({'id': 'n-mid', 'x': 0.2, 'y': 0.2});
      expect(
        () => NavigationGraph.fromJson(dup),
        throwsA(isA<NavigationFormatException>()),
      );
      final ghost = navGraphJson();
      (ghost['edges'] as List).add({
        'fromNodeId': 'n-mid',
        'toNodeId': 'ghost',
        'weight': 1,
      });
      expect(
        () => NavigationGraph.fromJson(ghost),
        _badField('edges[2].toNodeId'),
      );
      final neg = navGraphJson();
      (neg['edges'] as List)[0] = {
        'fromNodeId': 'n-entry',
        'toNodeId': 'n-mid',
        'weight': -1,
      };
      expect(() => NavigationGraph.fromJson(neg), _badField('edges[0].weight'));
    });

    test('hỏng: lối vào / neo trỏ node lạ, thiếu planKey', () {
      expect(
        () => NavigationGraph.fromJson(navGraphJson()..['entryNodeIds'] = ['x']),
        _badField('entryNodeIds[0]'),
      );
      expect(
        () => NavigationGraph.fromJson(
          navGraphJson()..['checkpointByBeaconId'] = {navBeacon: 'x'},
        ),
        throwsA(isA<NavigationFormatException>()),
      );
      expect(
        () => NavigationGraph.fromJson(navGraphJson()..remove('planKey')),
        _badField('planKey'),
      );
      expect(
        () => NavigationGraph.fromJson(navGraphJson()..['planKey'] = ''),
        _badField('planKey'),
      );
    });
  });

  group('NavigationRoute.fromJson', () {
    test('bình thường: node theo thứ tự, mốc, cost trừu tượng', () {
      final r = NavigationRoute.fromJson(navRouteJson());
      expect(r.nodes.map((n) => n.id), ['n-entry', 'n-mid', 'n-dest']);
      expect(r.planKey, navPlanKey);
      expect(r.attractionId, navAttr);
      expect(r.checkpoints.single.beaconId, navBeacon);
      expect(r.checkpoints.single.nodeId, 'n-mid');
      expect(r.totalCost, 3);
      expect(r.costUnit, 'COST');
    });

    test('biên: tuyến một node (bắt đầu ngay tại đích), không mốc', () {
      final r = NavigationRoute.fromJson(navRouteJson(nodeIds: ['n-dest']));
      expect(r.nodes, hasLength(1));
      expect(r.checkpoints, isEmpty);
    });

    test('hỏng: sai coordinateSpace, rỗng node, mốc ngoài tuyến, cost lạ', () {
      expect(
        () => NavigationRoute.fromJson(
          navRouteJson()..['coordinateSpace'] = {'type': 'GEO', 'planKey': 'a'},
        ),
        _badField('coordinateSpace.type'),
      );
      expect(
        () => NavigationRoute.fromJson(navRouteJson()..remove('coordinateSpace')),
        _badField('coordinateSpace'),
      );
      expect(
        () => NavigationRoute.fromJson(navRouteJson()..['nodes'] = []),
        _badField('nodes'),
      );
      expect(
        () => NavigationRoute.fromJson(
          navRouteJson()
            ..['checkpoints'] = [
              {'beaconId': navBeacon, 'nodeId': 'n-far'},
            ],
        ),
        _badField('checkpoints[0].nodeId'),
      );
      expect(
        () => NavigationRoute.fromJson(navRouteJson()..['totalCost'] = 'NaN'),
        _badField('totalCost'),
      );
      expect(
        () => NavigationRoute.fromJson(navRouteJson()..['totalCost'] = -1),
        _badField('totalCost'),
      );
    });
  });

  test('NavigationStart.toJson đúng body của backend', () {
    expect(const NavigationStart.entrance('n-entry').toJson(), {
      'type': 'ENTRANCE',
      'id': 'n-entry',
    });
    expect(const NavigationStart.node('n-mid').toJson(), {
      'type': 'NODE',
      'id': 'n-mid',
    });
    expect(const NavigationStart.beacon(navBeacon).toJson(), {
      'type': 'BEACON',
      'id': navBeacon,
    });
  });

  test('AttractionMap đọc planKey (null khi thiếu/rỗng)', () {
    expect(AttractionMap.fromJson(navMapJson()).planKey, navPlanKey);
    expect(AttractionMap.fromJson(navMapJson(planKey: null)).planKey, isNull);
    expect(
      AttractionMap.fromJson(navMapJson()..['planKey'] = '').planKey,
      isNull,
    );
  });

  group('ApiException.detailCode', () {
    test('đọc details[0].code; code cũ giữ nguyên', () async {
      final backend = NavBackend((_) => navError(409, 'INDOOR_NO_ROUTE'));
      try {
        await backend.api().get('/x');
        fail('phải ném');
      } on ApiException catch (e) {
        expect(e.statusCode, 409);
        expect(e.detailCode, 'INDOOR_NO_ROUTE');
        expect(e.code, isNull);
        expect(e.message, 'x');
      }
    });

    test('body chỉ có code (PAY2S_DISABLED) vẫn như cũ, detailCode null',
        () async {
      final backend = NavBackend(
        (_) => navJson({'message': 'off', 'code': 'PAY2S_DISABLED'}, 503),
      );
      try {
        await backend.api().get('/x');
        fail('phải ném');
      } on ApiException catch (e) {
        expect(e.code, 'PAY2S_DISABLED');
        expect(e.detailCode, isNull);
      }
    });

    test('details hỏng (không phải mảng / phần tử lạ / rỗng) → null', () async {
      for (final details in <Object?>['x', [], [1], [{'code': 5}], {'code': 'A'}]) {
        final backend = NavBackend(
          (_) => navJson({'message': 'm', 'details': details}, 400),
        );
        try {
          await backend.api().get('/x');
          fail('phải ném');
        } on ApiException catch (e) {
          expect(e.detailCode, isNull, reason: '$details');
        }
      }
    });
  });

  test('NavigationRepository: 200 sai định dạng → ApiException mã nội bộ',
      () async {
    final backend = NavBackend((_) => navJson({'graphId': 1}));
    final repo = NavigationRepository(api: backend.api());
    await expectLater(
      repo.fetchGraph(navAttr),
      throwsA(isA<ApiException>().having(
        (e) => e.detailCode,
        'detailCode',
        NavigationRepository.invalidDataCode,
      )),
    );
    expect(backend.requests.single.url.path,
        '/api/v1/attractions/$navAttr/navigation');
  });
}
