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
import 'package:smartheritage/data/ticket_repository.dart';
import 'package:smartheritage/screens/home/home_screen_v2.dart';
import 'package:smartheritage/screens/tickets/ticket_purchase_screen.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/services/ibeacon_scanner.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/state/beacon_scan_state.dart';
import 'package:smartheritage/theme/app_theme.dart';
import 'package:smartheritage/widgets/ticket_required_sheet.dart';

const _base = 'http://test.local/api/v1';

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

/// Beacon 101 thuộc Bảo tàng Huế (bán vé) — chưa có vé thì backend giấu:
/// resolve trả `resolved: false`, lookup 403. Beacon 999 là beacon lạ (404).
/// [paid] = khách đã mua vé, beacon 101 resolve ra hiện vật như thường.
class _Backend {
  bool paid = false;
  final paths = <String>[];

  ApiClient api() => ApiClient(
    baseUrl: _base,
    httpClient: MockClient((req) async {
      final path = req.url.path.replaceFirst('/api/v1', '');
      paths.add(path);
      if (path == '/beacons/resolve') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return _json({
          'candidates': [
            for (final b in body['beacons'] as List)
              b['minor'] == 101 && paid
                  ? {
                      'resolved': true,
                      'beaconId': 'b-101',
                      'proximityUuid': AppConfig.demoProximityUuid,
                      'major': 1,
                      'minor': 101,
                      'name': 'Beacon 101',
                      'artifactIds': ['uuid-1'],
                    }
                  : {'resolved': false, ...b as Map<String, dynamic>},
          ],
        });
      }
      if (path == '/beacons/lookup') {
        return req.url.queryParameters['minor'] == '101'
            ? _json({
                'message': 'An ACTIVE SitePass is required for this experience',
              }, 403)
            : _json({'message': 'No beacon'}, 404);
      }
      if (path == '/scans') return _json({'created': true}, 201);
      if (path == '/tourism-areas') {
        return _json([
          {'id': 'hue', 'name': 'Bảo tàng Huế'},
          {'id': 'fpt', 'name': 'Đại học FPT'},
        ]);
      }
      if (path == '/payments/packages') {
        final area = req.url.queryParameters['tourismAreaId'];
        return _json([
          if (area == 'hue')
            {
              'id': 'pkg-hue',
              'tourismAreaId': 'hue',
              'name': 'Vé người lớn',
              'amount': 50000,
            },
        ]);
      }
      if (path == '/payments/passes') return _json(const []);
      return _json(const []);
    }),
  );
}

void main() {
  final scan = BeaconScanController.instance;
  late _FakeSource source;
  late _Backend backend;
  late TicketRepository originalTickets;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    scan.stopScan();
    BeaconScanController.detectTicketRequired = true;
    source = _FakeSource();
    scan.sourceForTest = source;
    backend = _Backend();
    BeaconRepository.instance = BeaconRepository(api: backend.api());
    originalTickets = TicketRepository.instance;
    TicketRepository.instance = TicketRepository(api: backend.api());
    AuthController.instance.setTestSession();
    ArtifactRepository.instance.setArtifactsForTest([
      Artifact.fromJson({'id': 'uuid-1', 'name': 'Trống đồng Đông Sơn'}),
    ]);
  });

  tearDown(() {
    scan.stopScan();
    scan.sourceForTest = null;
    // Về mặc định của bản build (V2: có hỏi lookup).
    BeaconScanController.detectTicketRequired = AppConfig.homeV2;
    TicketRepository.instance = originalTickets;
    AuthController.instance.resetForTest();
    ArtifactRepository.instance.resetForTest();
  });

  int count(String path) => backend.paths.where((p) => p == path).length;

  test('beacon bị khoá vì chưa có vé: báo một lần mỗi phiên quét', () async {
    await scan.startScan();
    source.emit([_heard(101)]);
    await pumpEventQueue();

    expect(scan.ticketRequired, isTrue);
    expect(scan.detected, isNull);
    scan.consumeTicketRequired();

    source.emit([_heard(101)]);
    await pumpEventQueue();
    expect(scan.ticketRequired, isFalse);
    expect(count('/beacons/lookup'), 1);
    expect(count('/scans'), 0);
  });

  test('beacon lạ (lookup 404) vẫn im như cũ', () async {
    await scan.startScan();
    source.emit([_heard(999)]);
    await pumpEventQueue();

    expect(scan.ticketRequired, isFalse);
    expect(count('/beacons/lookup'), 1);
  });

  test('bản V1 cũ (HOME_V2=false) không hỏi lookup', () async {
    BeaconScanController.detectTicketRequired = false;
    await scan.startScan();
    source.emit([_heard(101)]);
    await pumpEventQueue();

    expect(scan.ticketRequired, isFalse);
    expect(count('/beacons/lookup'), 0);
  });

  test('mua vé xong thì hỏi lại backend và beacon ra hiện vật', () async {
    await scan.startScan();
    source.emit([_heard(101)]);
    await pumpEventQueue();
    expect(scan.ticketRequired, isTrue);

    backend.paid = true;
    scan.forgetTicketBeacons();
    source.emit([_heard(101)]);
    await pumpEventQueue();

    expect(count('/beacons/resolve'), 2);
    expect(scan.ticketRequired, isFalse);
    expect(scan.detected?.id, 'uuid-1');
  });

  testWidgets(
    'trang chủ V2: sheet "cần vé" → Mua vé mở thẳng địa điểm duy nhất '
    'đang bán vé',
    (tester) async {
      final catalog = ArtifactRepository(api: backend.api());
      await tester.runAsync(catalog.refresh);
      final original = ArtifactRepository.instance;
      ArtifactRepository.instance = catalog;
      addTearDown(() => ArtifactRepository.instance = original);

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

      expect(find.byType(TicketRequiredSheet), findsOneWidget);
      expect(find.text('Tính năng này cần gói đầy đủ'), findsOneWidget);

      // Ô lưới trang chủ cũng tên "Mở khoá đầy đủ" — nút của sheet nằm trên cùng.
      await tester.tap(find.text('Mở khoá đầy đủ').last);
      await tester.pumpAndSettle();

      expect(find.byType(TicketRequiredSheet), findsNothing);
      expect(find.byType(TicketPurchaseScreen), findsOneWidget);
      expect(find.text('Bảo tàng Huế'), findsOneWidget);
      expect(find.textContaining('Thanh toán 50.000'), findsOneWidget);

      scan.stopScan();
      await tester.pump();
    },
  );
}
