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
import 'package:smartheritage/screens/home/home_screen_v2.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/services/ibeacon_scanner.dart';
import 'package:smartheritage/state/audio_player_state.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/state/beacon_scan_state.dart';
import 'package:smartheritage/theme/app_theme.dart';
import 'package:smartheritage/widgets/beacon_choice_sheet.dart';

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

/// Beacon chung (một beacon phục vụ nhiều hiện vật) với cấu hình MẶC ĐỊNH —
/// test này cố ý KHÔNG gán `askToChoose`/`detectTicketRequired`.
///
/// 101 → hai hiện vật; 103 → một hiện vật; 105 → không hiện vật nào;
/// 107 → hai id không có trong danh mục; 999 → backend không biết.
void main() {
  final scan = BeaconScanController.instance;
  late _FakeSource source;
  late List<Map<String, dynamic>> scans;
  late List<String> paths;
  late bool resolveDown;
  late bool lookupDown;
  late FakeAudioPlayer player;
  late AudioPlayerController audio;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    scans = [];
    paths = [];
    resolveDown = false;
    lookupDown = false;
    scan.stopScan();
    source = _FakeSource();
    scan.sourceForTest = source;
    player = FakeAudioPlayer();
    audio = AudioPlayerController(player: player);
    AudioPlayerController.instance = audio;
    AuthController.instance.setTestSession();
    ArtifactRepository.instance.setArtifactsForTest([
      Artifact.fromJson({'id': 'uuid-1', 'name': 'Trống đồng Đông Sơn'}),
      Artifact.fromJson({
        'id': 'uuid-2',
        'name': 'Ấn vàng triều Nguyễn',
        'audioUrl': 'https://cdn.example/an-vang.mp3',
      }),
      Artifact.fromJson({'id': 'uuid-3', 'name': 'Tượng Phật A Di Đà'}),
    ]);
    BeaconRepository.instance = BeaconRepository(
      api: ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: MockClient((req) async {
          paths.add(req.url.path);
          if (req.url.path.endsWith('/beacons/lookup')) {
            if (lookupDown) throw http.ClientException('down');
            return _json({'status': 404, 'message': 'not found'}, 404);
          }
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          if (req.url.path.endsWith('/scans')) {
            scans.add(body);
            return _json({'created': true}, 201);
          }
          if (resolveDown) throw http.ClientException('down');
          return _json({
            'candidates': [
              for (final b in body['beacons'] as List)
                {
                  'resolved': b['minor'] != 999,
                  'beaconId': 'b-${b['minor']}',
                  'proximityUuid': AppConfig.demoProximityUuid,
                  'major': 1,
                  'minor': b['minor'],
                  'name': 'Beacon ${b['minor']}',
                  'artifactIds': switch (b['minor']) {
                    101 => ['uuid-1', 'uuid-2'],
                    103 => ['uuid-3'],
                    107 => ['gone-1', 'gone-2'],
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
    audio.close();
    AuthController.instance.resetForTest();
    ArtifactRepository.instance.resetForTest();
  });

  test('nhiều hiện vật: đưa danh sách, không tự chọn, /scans chưa kèm hiện vật',
      () async {
    await scan.startScan();
    source.emit([_heard(101)]);
    await pumpEventQueue();

    expect([for (final a in scan.detectedChoices) a.id], ['uuid-1', 'uuid-2']);
    expect(scans.single.containsKey('artifactId'), isFalse);
  });

  test('một hiện vật: giữ hành vi cũ (phát hiện thẳng, kèm hiện vật)',
      () async {
    await scan.startScan();
    source.emit([_heard(103)]);
    await pumpEventQueue();

    expect(scan.detected?.id, 'uuid-3');
    expect(scan.detectedChoices, isEmpty);
    expect(scans.single['artifactId'], 'uuid-3');
  });

  test('không hiện vật nào: im lặng, không vỡ', () async {
    await scan.startScan();
    source.emit([_heard(105)]);
    await pumpEventQueue();

    expect(scan.detected, isNull);
    expect(scan.detectedChoices, isEmpty);
    expect(scans, isEmpty);
  });

  test('id hiện vật không có trong danh mục (đã gỡ/danh mục rỗng): im lặng',
      () async {
    await scan.startScan();
    source.emit([_heard(107)]);
    await pumpEventQueue();
    expect(scan.detected, isNull);

    // Danh mục rỗng hẳn (backend chưa có hiện vật / chưa tải được).
    ArtifactRepository.instance.setArtifactsForTest(const []);
    source.emit([_heard(101)]);
    await pumpEventQueue();
    expect(scan.detected, isNull);
    expect(scan.detectedChoices, isEmpty);
  });

  test('resolve mất mạng: không vỡ, không phát hiện gì', () async {
    resolveDown = true;
    await scan.startScan();
    source.emit([_heard(101)]);
    await pumpEventQueue();

    expect(scan.isScanning, isTrue);
    expect(scan.detected, isNull);
    expect(scans, isEmpty);
  });

  test('lookup (kiểm tra cần vé) mất mạng: không vỡ, không báo cần vé',
      () async {
    lookupDown = true;
    await scan.startScan();
    source.emit([_heard(999)]);
    await pumpEventQueue();

    expect(paths.where((p) => p.endsWith('/beacons/lookup')), hasLength(1));
    expect(scan.ticketRequired, isFalse);
    expect(scan.detected, isNull);
  });

  testWidgets('trang chủ mặc định: beacon chung mở danh sách chọn, không tự phát',
      (tester) async {
    tester.view.physicalSize = const Size(800 * 3, 1200 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: HomeScreenV2()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await scan.startScan();
    source.emit([_heard(101)]);
    await tester.pumpAndSettle();

    expect(find.byType(BeaconChoiceSheet), findsOneWidget);
    expect(audio.artifact, isNull);
    expect(player.lastUrl, isNull);

    scan.stopScan();
    await tester.pump();
  });
}
