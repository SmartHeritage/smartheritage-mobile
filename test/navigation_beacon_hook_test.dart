import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartheritage/config.dart';
import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/beacon_repository.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/data/navigation_repository.dart';
import 'package:smartheritage/screens/navigation/indoor_navigation_screen.dart';
import 'package:smartheritage/services/checkpoint_stabilizer.dart';
import 'package:smartheritage/services/ibeacon_scanner.dart';
import 'package:smartheritage/state/beacon_scan_state.dart';
import 'package:smartheritage/state/navigation_controller.dart';
import 'package:smartheritage/theme/app_theme.dart';

import 'support/navigation_fixtures.dart';

BeaconIdentity _id(int minor) => BeaconIdentity(
  proximityUuid: AppConfig.demoProximityUuid,
  major: 1,
  minor: minor,
);

HeardBeacon _heard(int minor, {int? rssi = -60, double meters = 1}) =>
    HeardBeacon(identity: _id(minor), distanceMeters: meters, rssi: rssi);

class _FakeSource implements BeaconSource {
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

/// 101 = mốc của đồ thị chỉ đường; 102 = beacon hợp lệ nhưng thuộc điểm
/// tham quan khác; 999 = beacon lạ.
http.Response _resolve(http.Request req) {
  if (req.url.path.endsWith('/scans')) return navJson({'created': true}, 201);
  final body = jsonDecode(req.body) as Map<String, dynamic>;
  final asked = [
    for (final b in body['beacons'] as List) (b as Map)['minor'] as int,
  ];
  return navJson({
    'candidates': [
      for (final minor in asked)
        {
          'resolved': minor != 999,
          'beaconId': switch (minor) {
            101 => navBeacon.toUpperCase(),
            102 => navForeignBeacon,
            _ => null,
          },
          'proximityUuid': AppConfig.demoProximityUuid,
          'major': 1,
          'minor': minor,
          'name': 'Beacon $minor',
          'artifactIds': minor == 101 ? [navArtifact] : <String>[],
        },
    ],
  });
}

void main() {
  final scan = BeaconScanController.instance;
  late _FakeSource source;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    scan.stopScan();
    source = _FakeSource();
    scan.sourceForTest = source;
    BeaconRepository.instance = BeaconRepository(api: NavBackend(_resolve).api());
    ArtifactRepository.instance.setArtifactsForTest([
      Artifact.fromJson({
        'id': navArtifact,
        'name': 'Ấn vàng',
        'attractionId': navAttr,
      }),
    ]);
  });

  tearDown(() {
    scan.stopScan();
    scan.sourceForTest = null;
    ArtifactRepository.instance.resetForTest();
  });

  test('sightings: phát mọi nhịp (cả nhịp rỗng), chỉ map beacon đã resolve',
      () async {
    final batches = <BeaconSightingBatch>[];
    final sub = scan.sightings.listen(batches.add);
    addTearDown(sub.cancel);
    await scan.startScan();

    source.emit([_heard(101, rssi: -58), _heard(999, rssi: -70)]);
    await pumpEventQueue();
    // Nhịp đầu: chưa resolve xong thì chưa có id.
    expect(batches, hasLength(1));
    expect(batches.first.heard, hasLength(2));
    expect(batches.first.beaconIdOf, isEmpty);

    source.emit([_heard(101, rssi: -61), _heard(999, rssi: -70)]);
    source.emit([]);
    await pumpEventQueue();
    expect(batches, hasLength(3));
    expect(batches[1].rssiByBeaconId, {navBeacon.toUpperCase(): -61});
    expect(batches[2].heard, isEmpty);

    // Luồng báo hiện vật cũ vẫn chạy như trước.
    expect(scan.detected?.id, navArtifact);
  });

  test('không ai nghe thì không phát; tắt quét thì không còn nhịp', () async {
    await scan.startScan();
    source.emit([_heard(101)]);
    await pumpEventQueue();
    final batches = <BeaconSightingBatch>[];
    final sub = scan.sightings.listen(batches.add);
    addTearDown(sub.cancel);
    scan.stopScan();
    source.emit([_heard(101)]);
    await pumpEventQueue();
    expect(batches, isEmpty);
  });

  testWidgets(
    'màn chỉ đường: mốc ổn định → hỏi khách; xác nhận mới tính tuyến BEACON; '
    'beacon điểm tham quan khác không được gợi ý',
    (tester) async {
      tester.view.physicalSize = const Size(800 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final backend = NavBackend(navHappy());
      final api = backend.api();
      final nav = NavigationController(
        attractionId: navAttr,
        artifactId: navArtifact,
        repository: NavigationRepository(api: api),
        mapLoader: ArtifactRepository(api: api).fetchAttractionMap,
      );
      addTearDown(nav.dispose);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: IndoorNavigationScreen(
          artifact: ArtifactRepository.instance.tryById(navArtifact)!,
          attractionId: navAttr,
          controller: nav,
          debugPlanAspectRatio: 1.5,
          stabilizerConfig: const CheckpointStabilizerConfig(
            minSamples: 2,
            minDwell: Duration.zero,
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.runAsync(() => scan.startScan());
      await tester.pump();

      // Chỉ beacon điểm khác (102) — mạnh mấy cũng không được gợi ý.
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() async {
          source.emit([_heard(102, rssi: -40)]);
          await pumpEventQueue();
        });
      }
      await tester.pump();
      expect(find.byKey(const ValueKey('indoor-nav-beacon-suggestion')),
          findsNothing);

      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() async {
          source.emit([_heard(101, rssi: -60), _heard(102, rssi: -40)]);
          await pumpEventQueue();
        });
      }
      await tester.pump();
      expect(find.byKey(const ValueKey('indoor-nav-beacon-suggestion')),
          findsOneWidget);
      expect(find.text('Đã nhận diện gần mốc Mốc sảnh'), findsOneWidget);
      // Chưa xác nhận thì chưa có request tính tuyến nào.
      expect(backend.routeCalls(), isEmpty);

      await tester.tap(find.text('Dùng làm điểm bắt đầu'));
      await tester.runAsync(() => pumpEventQueue());
      await tester.pumpAndSettle();
      final call = backend.routeCalls().single;
      expect((jsonDecode(call.body) as Map)['start'],
          {'type': 'BEACON', 'id': navBeacon});
      expect(nav.status, NavigationStatus.routeAvailable);
      // Đã dùng mốc này → không hỏi lại.
      expect(find.byKey(const ValueKey('indoor-nav-beacon-suggestion')),
          findsNothing);
    },
  );
}
