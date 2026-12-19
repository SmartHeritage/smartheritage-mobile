import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smartheritage/config.dart';
import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/attraction.dart';
import 'package:smartheritage/data/beacon_repository.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/data/ticket_repository.dart';
import 'package:smartheritage/l10n/l10n.dart';
import 'package:smartheritage/screens/home/home_screen_v2.dart';
import 'package:smartheritage/screens/tickets/ticket_purchase_screen.dart';
import 'package:smartheritage/screens/tickets/ticket_widgets.dart';
import 'package:smartheritage/screens/tickets/tickets_screen.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/services/ibeacon_scanner.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/state/beacon_scan_state.dart';
import 'package:smartheritage/theme/app_theme.dart';

const _base = 'http://test.local/api/v1';
const _orderId = '11111111-2222-4333-8444-555555555555';
const _payUrl = 'https://pay2s.example/pay/abc';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

const _hue = TourismArea(id: 'hue', name: 'Bảo tàng Huế');

Map<String, dynamic> _package(String areaId) => {
  'id': 'pkg-$areaId',
  'tourismAreaId': areaId,
  'code': 'STD',
  'name': 'Vé người lớn',
  'description': 'Vào cửa cả ngày',
  'amount': 50000,
  'currency': 'VND',
  'status': 'ACTIVE',
};

Map<String, dynamic> _order(
  String status, {
  String? payUrl = _payUrl,
  String visitDate = '2026-12-23',
}) => {
  'id': _orderId,
  'tourismAreaId': 'hue',
  'packageName': 'Vé người lớn',
  'amount': 50000,
  'currency': 'VND',
  'status': status,
  'visitDate': visitDate,
  'paymentExpiresAt': '2026-12-18T10:15:00+07:00',
  'needsAttention': false,
  'attentionReason': null,
  'payUrl': payUrl,
  'initializationError': null,
};

Map<String, dynamic> _passJson({
  String id = 'pass-hue',
  String orderId = _orderId,
  String areaId = 'hue',
  String areaName = 'Bảo tàng Huế',
  String packageName = 'Vé người lớn',
  String amountVnd = '50000',
  String channel = 'VISITOR_SELF_SERVICE',
  String visitDate = '2026-12-23',
  String validFrom = '2026-12-23T08:00:00+07:00',
  String validUntil = '2026-12-23T17:00:00+07:00',
  String status = 'NOT_ACTIVATED',
  String? activatedAt,
  String? activationMethod,
  String? usedAt,
  String? expiredAt,
  String? refundedAt,
}) => {
  'id': id,
  'paymentOrderId': orderId,
  'tourismAreaId': areaId,
  'tourismAreaName': areaName,
  'packageName': packageName,
  'amountVnd': amountVnd,
  'channel': channel,
  'visitDate': visitDate,
  'validFrom': validFrom,
  'validUntil': validUntil,
  'status': status,
  'activatedAt': activatedAt,
  'activationMethod': activationMethod,
  'usedAt': usedAt,
  'expiredAt': expiredAt,
  'refundedAt': refundedAt,
};

Map<String, dynamic> _visitDatesJson({
  String areaId = 'hue',
  int maxAdvanceDays = 30,
  int closingWarningMinutes = 30,
  List<Map<String, dynamic>>? days,
}) => {
  'tourismAreaId': areaId,
  'maxAdvanceDays': maxAdvanceDays,
  'closingWarningMinutes': closingWarningMinutes,
  'days':
      days ??
      [
        {
          'date': '2026-12-18',
          'available': false,
          'reason': 'AFTER_CLOSING',
        },
        {
          'date': '2026-12-19',
          'available': false,
          'reason': 'CLOSED_WEEKDAY',
        },
        {
          'date': '2026-12-20',
          'available': false,
          'reason': 'CLOSED_DATE',
          'note': 'Bảo trì định kỳ',
        },
        {
          'date': '2026-12-23',
          'available': true,
          'opensAt': '2026-12-23T08:00:00+07:00',
          'closesAt': '2026-12-23T17:00:00+07:00',
        },
        {
          'date': '2026-12-25',
          'available': true,
          'opensAt': '2026-12-25T08:00:00+07:00',
          'closesAt': '2026-12-25T17:00:00+07:00',
        },
      ],
};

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

class _Backend {
  final requests = <http.Request>[];
  Set<String> selling = {'hue'};
  List<Map<String, dynamic>> passes = [];
  Map<String, dynamic> visitDates = _visitDatesJson();
  List<Map<String, dynamic>> entranceBeacons = [
    {
      'id': 'beacon-gate-1',
      'uuid': AppConfig.demoProximityUuid,
      'major': 1,
      'minor': 101,
    },
  ];
  String orderStatus = 'PENDING';
  bool failCreateOrderNetwork = false;
  http.Response? createResponse;
  http.Response? activateResponse;

  ApiClient api() => ApiClient(
    baseUrl: _base,
    httpClient: MockClient((req) async {
      requests.add(req);
      final path = req.url.path.replaceFirst('/api/v1', '');
      if (path == '/tourism-areas') {
        return _json([
          {'id': 'hue', 'name': 'Bảo tàng Huế'},
          {'id': 'hn', 'name': 'Hoàng thành'},
        ]);
      }
      if (path == '/payments/packages') {
        final area = req.url.queryParameters['tourismAreaId']!;
        return _json(selling.contains(area) ? [_package(area)] : []);
      }
      if (path == '/payments/visit-dates') {
        final area = req.url.queryParameters['tourismAreaId'] ?? 'hue';
        return _json({...visitDates, 'tourismAreaId': area});
      }
      if (path == '/payments/passes' && req.method == 'GET') {
        final area = req.url.queryParameters['tourismAreaId'];
        final filtered = area == null
            ? passes
            : passes.where((p) => p['tourismAreaId'] == area).toList();
        return _json(filtered);
      }
      if (path == '/payments/entrance-beacons') {
        final area = req.url.queryParameters['tourismAreaId'] ?? 'hue';
        return _json({
          'tourismAreaId': area,
          'hasDesignatedEntrance': true,
          'beacons': entranceBeacons,
        });
      }
      if (path.startsWith('/payments/passes/') &&
          path.endsWith('/activate') &&
          req.method == 'POST') {
        if (activateResponse != null) return activateResponse!;
        final id = path.split('/')[3];
        final index = passes.indexWhere((p) => p['id'] == id);
        final current = index >= 0 ? passes[index] : _passJson(id: id);
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final updated = {
          ...current,
          'status': 'ACTIVATED',
          'activatedAt': '2026-12-23T09:00:00+07:00',
          'activationMethod': body['method'],
        };
        if (index >= 0) {
          passes[index] = updated;
        } else {
          passes.add(updated);
        }
        return _json(updated);
      }
      if (path == '/payments/orders' && req.method == 'POST') {
        if (failCreateOrderNetwork) {
          throw http.ClientException('offline');
        }
        if (createResponse != null) return createResponse!;
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return _json(
          _order('PENDING', visitDate: body['visitDate'] as String),
          201,
        );
      }
      if (path == '/payments/orders/$_orderId/cancel-link' &&
          req.method == 'POST') {
        orderStatus = 'CANCELLED';
        return _json(_order(orderStatus));
      }
      if (path == '/payments/orders/$_orderId/cancel' && req.method == 'POST') {
        createResponse = null;
        return _json(_order('CANCELLED', payUrl: null));
      }
      if (path == '/payments/orders/$_orderId') {
        if (orderStatus == 'PAID' && passes.isEmpty) {
          passes.add(_passJson(status: 'NOT_ACTIVATED'));
        }
        return _json(_order(orderStatus));
      }
      if (path == '/beacons/resolve') {
        final hasActivated = passes.any((p) => p['status'] == 'ACTIVATED');
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return _json({
          'candidates': [
            for (final b in body['beacons'] as List)
              hasActivated && b['minor'] == 101
                  ? {
                      'resolved': true,
                      'beaconId': 'beacon-gate-1',
                      'proximityUuid': AppConfig.demoProximityUuid,
                      'major': 1,
                      'minor': 101,
                      'name': 'Cổng Huế',
                      'artifactIds': ['art-1'],
                    }
                  : {'resolved': false, ...b as Map<String, dynamic>},
          ],
        });
      }
      if (path == '/beacons/lookup') {
        return _json({'message': 'SitePass required'}, 403);
      }
      if (path == '/scans') {
        return _json({'created': true}, 201);
      }
      return _json(const []);
    }),
  );
}

void main() {
  final viL10n = lookupAppLocalizations(const Locale('vi'));

  group('1. Parse model & hợp đồng VE-API v1', () {
    test('parse SitePass đủ 5 trạng thái và các trường hợp đồng 3.4', () {
      const mapping = {
        'NOT_ACTIVATED': TicketStatus.notActivated,
        'ACTIVATED': TicketStatus.activated,
        'USED': TicketStatus.used,
        'EXPIRED': TicketStatus.expired,
        'REFUNDED': TicketStatus.refunded,
      };
      for (final entry in mapping.entries) {
        final pass = SitePass.fromJson(
          _passJson(
            id: 'pass-${entry.key}',
            status: entry.key,
            activatedAt: entry.value == TicketStatus.activated
                ? '2026-12-23T08:15:00+07:00'
                : null,
            activationMethod: entry.value == TicketStatus.activated
                ? 'BEACON'
                : null,
            usedAt: entry.value == TicketStatus.used
                ? '2026-12-23T17:00:00+07:00'
                : null,
            expiredAt: entry.value == TicketStatus.expired
                ? '2026-12-23T17:00:00+07:00'
                : null,
            refundedAt: entry.value == TicketStatus.refunded
                ? '2026-12-22T11:00:00+07:00'
                : null,
          ),
        );
        expect(pass.status, entry.value);
        expect(pass.paymentOrderId, _orderId);
        expect(pass.tourismAreaName, 'Bảo tàng Huế');
        expect(pass.packageName, 'Vé người lớn');
        expect(pass.amountVnd, 50000);
        expect(pass.channel, PaymentChannel.visitorSelfService);
        expect(pass.visitDate, '2026-12-23');
      }

      // Nhãn tiếng Việt và 5 màu trạng thái tách biệt hoàn toàn.
      expect(TicketStatus.notActivated.label(viL10n), 'Chưa kích hoạt');
      expect(TicketStatus.activated.label(viL10n), 'Đã kích hoạt');
      expect(TicketStatus.used.label(viL10n), 'Đã sử dụng');
      expect(TicketStatus.expired.label(viL10n), 'Hết hạn');
      expect(TicketStatus.refunded.label(viL10n), 'Đã hoàn tiền');
      final distinctColors = {
        for (final s in TicketStatus.values) ticketStatusColor(s),
      };
      expect(distinctColors, hasLength(5));
    });

    test('parse visit-dates (3.1), PaymentOrder EXPIRED (3.3) và entrance-beacons (3.6)', () {
      final schedule = VisitDatesSchedule.fromJson(_visitDatesJson());
      expect(schedule.tourismAreaId, 'hue');
      expect(schedule.maxAdvanceDays, 30);
      expect(schedule.closingWarningMinutes, 30);
      expect(schedule.days, hasLength(5));
      expect(schedule.firstAvailableDay?.date, '2026-12-23');
      expect(
        schedule.dayFor('2026-12-20')?.reason,
        DayUnavailableReason.closedDate,
      );
      expect(schedule.dayFor('2026-12-20')?.note, 'Bảo trì định kỳ');

      final expiredOrder = PaymentOrder.fromJson(_order('EXPIRED'));
      expect(expiredOrder.status, PaymentOrderStatus.expired);
      expect(expiredOrder.visitDate, '2026-12-23');
      expect(expiredOrder.paymentExpiresAt, isNotNull);

      final entrance = EntranceBeaconsResult.fromJson({
        'tourismAreaId': 'hue',
        'hasDesignatedEntrance': true,
        'beacons': [
          {
            'id': 'b1',
            'uuid': AppConfig.demoProximityUuid,
            'major': 1,
            'minor': 101,
          },
        ],
      });
      expect(
        entrance.matches(
          BeaconIdentity(
            proximityUuid: AppConfig.demoProximityUuid.toUpperCase(),
            major: 1,
            minor: 101,
          ),
        ),
        isTrue,
      );

      // Hợp đồng v1.1 mục 7.4: BE có thể gửi `proximityUuid` thay cho `uuid`.
      final alias = EntranceBeaconsResult.fromJson({
        'tourismAreaId': 'hue',
        'hasDesignatedEntrance': false,
        'beacons': [
          {
            'id': 'b2',
            'proximityUuid': AppConfig.demoProximityUuid,
            'major': 1,
            'minor': 102,
          },
        ],
      });
      expect(
        alias.matches(
          BeaconIdentity(
            proximityUuid: AppConfig.demoProximityUuid,
            major: 1,
            minor: 102,
          ),
        ),
        isTrue,
      );

      // Mục 7.5: có beacon cổng nhưng đều không hoạt động → danh sách rỗng,
      // không beacon nào được coi là cổng.
      final offline = EntranceBeaconsResult.fromJson({
        'tourismAreaId': 'hue',
        'hasDesignatedEntrance': true,
        'beacons': <Object>[],
      });
      expect(offline.beacons, isEmpty);
      expect(
        offline.matches(
          BeaconIdentity(
            proximityUuid: AppConfig.demoProximityUuid,
            major: 1,
            minor: 101,
          ),
        ),
        isFalse,
      );
    });

    test('malformed ticket fields never grant access or leak a TypeError', () {
      for (final change in <String, dynamic>{
        'id': 42,
        'tourismAreaId': '',
        'amount': '25000',
        'payUrl': false,
        'status': 'UNRECOGNIZED',
        'packageName': 10,
        'merchantOrderId': true,
        'visitDate': '23-12-2026',
      }.entries) {
        expect(
          () => PaymentOrder.fromJson(
            _order('PENDING')..[change.key] = change.value,
          ),
          throwsA(isA<ApiException>()),
          reason: change.key,
        );
      }
      expect(
        () => SitePackage.fromJson(_package('hue')..remove('amount')),
        throwsA(isA<ApiException>()),
      );
      expect(
        () => SitePass.fromJson(_passJson()..['status'] = 'ACTIVE'),
        throwsA(isA<ApiException>()),
      );
      expect(
        () => SitePass.fromJson(_passJson()..['amountVnd'] = 50000),
        throwsA(isA<ApiException>()),
      );
      expect(
        () => SitePass.fromJson(_passJson()..['validUntil'] = 'bad'),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('2. Ánh xạ code lỗi và lý do ngày khóa sang câu hiển thị', () {
    test('bảng 6 lý do DayUnavailableReason', () {
      expect(
        formatUnavailableDayReason(DayUnavailableReason.past, viL10n),
        'Ngày đã qua',
      );
      expect(
        formatUnavailableDayReason(DayUnavailableReason.afterClosing, viL10n),
        'Hôm nay đã hết giờ mở cửa',
      );
      expect(
        formatUnavailableDayReason(
          DayUnavailableReason.tooFar,
          viL10n,
          maxAdvanceDays: 30,
        ),
        'Chỉ đặt trước tối đa 30 ngày',
      );
      expect(
        formatUnavailableDayReason(DayUnavailableReason.closedWeekday, viL10n),
        'Địa điểm không mở cửa ngày này',
      );
      expect(
        formatUnavailableDayReason(
          DayUnavailableReason.closedDate,
          viL10n,
          note: 'Bảo trì định kỳ',
        ),
        'Địa điểm đóng cửa: Bảo trì định kỳ',
      );
      expect(
        formatUnavailableDayReason(DayUnavailableReason.noOpeningHours, viL10n),
        'Địa điểm chưa mở bán vé',
      );
    });

    test('dịch lỗi theo code (mục 2 hợp đồng & bảng 8.3 nghiệp vụ), không dò message', () {
      final originalCatalog = ArtifactRepository.instance;
      addTearDown(() => ArtifactRepository.instance = originalCatalog);
      ArtifactRepository.instance.setArtifactsForTest(
        const [],
        areas: const [
          TourismArea(id: 'hue', name: 'Bảo tàng Huế'),
          TourismArea(id: 'hn', name: 'Hoàng thành Thăng Long'),
        ],
      );

      final already = translateTicketApiError(
        ApiException(
          'arbitrary server english text',
          statusCode: 409,
          code: 'TICKET_ALREADY_EXISTS',
          details: {'ticketId': 't-1', 'visitDate': '2026-12-23'},
        ),
        l10n: viL10n,
        areaName: 'Bảo tàng Huế',
      );
      expect(already.alreadyOwned, isTrue);
      expect(already.message, 'Bạn đã có vé cho Bảo tàng Huế ngày 23/12');

      final invalidDay = translateTicketApiError(
        ApiException(
          'ignored text',
          statusCode: 422,
          code: 'VISIT_DATE_INVALID',
          details: {'reason': 'TOO_FAR'},
        ),
        l10n: viL10n,
        maxAdvanceDays: 30,
      );
      expect(invalidDay.message, 'Chỉ đặt trước tối đa 30 ngày');

      expect(
        translateTicketApiError(
          ApiException(
            'ignored',
            statusCode: 409,
            code: 'OPENING_HOURS_REQUIRED',
          ),
          l10n: viL10n,
        ).message,
        'Địa điểm chưa mở bán vé',
      );

      expect(
        translateTicketApiError(
          ApiException(
            'ignored',
            statusCode: 409,
            code: 'ACTIVATION_TOO_EARLY',
            details: {'visitDate': '2026-12-25'},
          ),
          l10n: viL10n,
        ).message,
        'Vé của bạn có hiệu lực ngày 25/12. Hôm nay chưa thể kích hoạt.',
      );

      expect(
        translateTicketApiError(
          ApiException(
            'ignored',
            statusCode: 409,
            code: 'TICKET_EXPIRED',
            details: {'visitDate': '2026-12-10'},
          ),
          l10n: viL10n,
        ).message,
        'Vé đã hết hạn vào ngày 10/12.',
      );

      expect(
        translateTicketApiError(
          ApiException(
            'ignored',
            statusCode: 409,
            code: 'OUTSIDE_OPENING_HOURS',
            details: {
              'opensAt': '2026-12-23T08:00:00+07:00',
              'closesAt': '2026-12-23T17:00:00+07:00',
            },
          ),
          l10n: viL10n,
          areaName: 'Bảo tàng Huế',
        ).message,
        'Bảo tàng Huế mở cửa từ 08:00 đến 17:00.',
      );

      expect(
        translateTicketApiError(
          ApiException(
            'ignored',
            statusCode: 409,
            code: 'WRONG_SITE',
            details: {'ticketTourismAreaId': 'hn'},
          ),
          l10n: viL10n,
        ).message,
        'Vé này dùng cho Hoàng thành Thăng Long.',
      );

      expect(
        translateTicketApiError(
          ApiException('ignored', statusCode: 422, code: 'BEACON_INVALID'),
          l10n: viL10n,
        ).message,
        contains('beacon'),
      );
    });
  });

  group('3. Widget test: lịch chọn ngày, xác nhận mua vé, Vé của tôi & kích hoạt', () {
    late _Backend backend;
    late List<Uri> opened;
    late TicketRepository originalRepo;
    late ArtifactRepository originalCatalog;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      BeaconScanController.instance.stopScan();
      backend = _Backend();
      opened = [];
      originalRepo = TicketRepository.instance;
      originalCatalog = ArtifactRepository.instance;
      TicketRepository.instance = TicketRepository(api: backend.api());
      TicketPurchaseScreen.openUrl = (url) async {
        opened.add(url);
        return true;
      };
      TicketPurchaseScreen.pollInterval = const Duration(seconds: 1);
      TicketPurchaseScreen.clock = () =>
          DateTime.parse('2026-12-18T18:00:00+07:00');
      TicketsScreen.clock = () => DateTime.parse('2026-12-23T10:00:00+07:00');
      AuthController.instance.setTestSession();
    });

    tearDown(() {
      BeaconScanController.instance.stopScan();
      BeaconScanController.instance.sourceForTest = null;
      BeaconScanController.instance.resetClockForTest();
      TicketRepository.instance = originalRepo;
      ArtifactRepository.instance = originalCatalog;
      TicketPurchaseScreen.clock = DateTime.now;
      TicketsScreen.clock = DateTime.now;
      AuthController.instance.resetForTest();
    });

    Future<void> openPurchase(WidgetTester tester) async {
      tester.view.physicalSize = const Size(430 * 3, 932 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const TicketPurchaseScreen(area: _hue),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> close(WidgetTester tester) =>
        tester.pumpWidget(const SizedBox());

    testWidgets(
      'lịch chọn ngày: mặc định chọn ngày hợp lệ gần nhất; ngày bị khóa không chọn được và hiện đúng lý do',
      (tester) async {
        await openPurchase(tester);

        // Ngày đã qua (15/12) → không đổi lựa chọn, hiện "Ngày đã qua".
        await tester.tap(find.byKey(const ValueKey('visit-day-2026-12-15')));
        await tester.pumpAndSettle();
        expect(find.text('Ngày đã qua'), findsOneWidget);

        // Hôm nay đã hết giờ (18/12) → hiện "Hôm nay đã hết giờ mở cửa".
        await tester.tap(find.byKey(const ValueKey('visit-day-2026-12-18')));
        await tester.pumpAndSettle();
        expect(find.text('Hôm nay đã hết giờ mở cửa'), findsOneWidget);

        // Ngày nghỉ trong tuần (19/12).
        await tester.tap(find.byKey(const ValueKey('visit-day-2026-12-19')));
        await tester.pumpAndSettle();
        expect(find.text('Địa điểm không mở cửa ngày này'), findsOneWidget);

        // Ngày đóng cửa có ghi chú (20/12).
        await tester.tap(find.byKey(const ValueKey('visit-day-2026-12-20')));
        await tester.pumpAndSettle();
        expect(find.text('Địa điểm đóng cửa: Bảo trì định kỳ'), findsOneWidget);

        // Chuyển sang tháng 01/2027, chọn ngày quá 30 ngày tới (25/01/2027) → báo TOO_FAR.
        await tester.tap(find.byKey(const ValueKey('calendar-next-month')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('visit-day-2027-01-25')));
        await tester.pumpAndSettle();
        expect(find.text('Chỉ đặt trước tối đa 30 ngày'), findsOneWidget);

        // Bấm Tiếp tục → vẫn đang chọn mặc định ngày hợp lệ gần nhất 23/12/2026 (thứ Tư)!
        final continueBtn = find.byKey(
          const ValueKey('continue-confirm-button'),
        );
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();
        expect(find.text('23/12/2026'), findsOneWidget);
        expect(
          find.text('08:00 – 17:00, thứ Tư 23/12/2026'),
          findsOneWidget,
        );
        expect(
          formatValidityWindow(
            DateTime.parse('2026-12-22T08:00:00+07:00'),
            DateTime.parse('2026-12-22T17:00:00+07:00'),
            visitDate: '2026-12-22',
          ),
          '08:00 – 17:00, thứ Ba 22/12/2026',
        );
        expect(
          find.text(
            'Vé chỉ có hiệu lực đúng ngày đã chọn, không đổi ngày, không hoàn tiền.',
          ),
          findsOneWidget,
        );
        await close(tester);
      },
    );

    testWidgets(
      'xác nhận & thanh toán: gửi visitDate + Idempotency-Key, giữ khóa khi lỗi mạng, đổi khóa khi mở lại màn xác nhận',
      (tester) async {
        backend.failCreateOrderNetwork = true;
        backend.createResponse = null;

        await openPurchase(tester);
        final continueBtn = find.byKey(
          const ValueKey('continue-confirm-button'),
        );
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        // Lần 1 mất mạng → lần 2 bấm lại phải giữ nguyên Idempotency-Key.
        final payBtn = find.byKey(const ValueKey('pay-ticket-button'));
        await tester.ensureVisible(payBtn);
        await tester.tap(payBtn);
        await settle(tester);
        backend.failCreateOrderNetwork = false;
        await tester.tap(payBtn);
        await settle(tester);

        final postOrders = backend.requests
            .where(
              (r) =>
                  r.method == 'POST' && r.url.path.endsWith('/payments/orders'),
            )
            .toList();
        expect(postOrders, hasLength(2));
        expect(
          jsonDecode(postOrders.first.body),
          {'tourismAreaId': 'hue', 'visitDate': '2026-12-23'},
        );
        expect(
          postOrders[0].headers['Idempotency-Key'],
          equals(postOrders[1].headers['Idempotency-Key']),
        );
        expect(opened, [Uri.parse(_payUrl)]);

        // Đơn chuyển sang EXPIRED → báo "Đơn đã hết hạn thanh toán" và cho mua lại bằng khóa mới.
        backend.orderStatus = 'EXPIRED';
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);
        expect(find.text('Đơn đã hết hạn thanh toán'), findsOneWidget);

        // Quay ra đổi ngày rồi mở lại màn xác nhận → sinh khóa mới.
        final changeDateBtn = find.byKey(
          const ValueKey('change-visit-date-button'),
        );
        await tester.ensureVisible(changeDateBtn);
        await tester.tap(changeDateBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('visit-day-2026-12-25')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();
        await tester.ensureVisible(payBtn);
        await tester.tap(payBtn);
        await settle(tester);

        final allPosts = backend.requests
            .where(
              (r) =>
                  r.method == 'POST' && r.url.path.endsWith('/payments/orders'),
            )
            .toList();
        expect(allPosts, hasLength(3));
        expect(
          allPosts[2].headers['Idempotency-Key'],
          isNot(equals(allPosts[0].headers['Idempotency-Key'])),
        );
        expect(
          jsonDecode(allPosts[2].body),
          {'tourismAreaId': 'hue', 'visitDate': '2026-12-25'},
        );
        await close(tester);
      },
    );

    testWidgets(
      'TICKET_ALREADY_EXISTS: hiện đúng câu báo kèm nút Xem vé mở màn Vé của tôi',
      (tester) async {
        backend.createResponse = _json({
          'code': 'TICKET_ALREADY_EXISTS',
          'message': 'Conflict',
          'details': {'ticketId': 'pass-hue', 'visitDate': '2026-12-23'},
        }, 409);
        backend.passes = [_passJson(status: 'NOT_ACTIVATED')];

        await openPurchase(tester);
        await tester.tap(find.byKey(const ValueKey('continue-confirm-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pay-ticket-button')));
        await settle(tester);

        expect(
          find.text('Bạn đã có vé cho Bảo tàng Huế ngày 23/12'),
          findsWidgets,
        );
        final viewBtn = find.byKey(const ValueKey('view-my-tickets-button'));
        expect(viewBtn, findsOneWidget);

        await tester.tap(viewBtn);
        await tester.pumpAndSettle();
        expect(find.byType(TicketsScreen), findsOneWidget);
        expect(find.text('Vé của tôi'), findsOneWidget);
        await close(tester);
      },
    );

    testWidgets(
      'Vé của tôi & điều kiện nút Kích hoạt: chia 2 nhóm, đủ 5 trạng thái, nút Kích hoạt chỉ hiện cho NOT_ACTIVATED đúng hôm nay và trong giờ mở cửa',
      (tester) async {
        tester.view.physicalSize = const Size(430 * 3, 1200 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        // Giờ hiện tại là 10:00 ngày 23/12/2026 (trong giờ mở cửa 08:00–17:00).
        TicketsScreen.clock = () =>
            DateTime.parse('2026-12-23T10:00:00+07:00');
        backend.passes = [
          // 1. NOT_ACTIVATED đúng hôm nay + trong giờ mở cửa → CÓ nút Kích hoạt.
          _passJson(
            id: 'p-today',
            visitDate: '2026-12-23',
            validFrom: '2026-12-23T08:00:00+07:00',
            validUntil: '2026-12-23T17:00:00+07:00',
            status: 'NOT_ACTIVATED',
          ),
          // 2. NOT_ACTIVATED của ngày mai (25/12) → KHÔNG có nút Kích hoạt.
          _passJson(
            id: 'p-future',
            areaName: 'Hoàng thành',
            visitDate: '2026-12-25',
            validFrom: '2026-12-25T08:00:00+07:00',
            validUntil: '2026-12-25T17:00:00+07:00',
            status: 'NOT_ACTIVATED',
          ),
          // 3. ACTIVATED → hiện "Hiệu lực đến 17:00 hôm nay", KHÔNG có nút Kích hoạt.
          _passJson(
            id: 'p-active',
            areaName: 'Văn Miếu',
            visitDate: '2026-12-23',
            validFrom: '2026-12-23T08:00:00+07:00',
            validUntil: '2026-12-23T17:00:00+07:00',
            status: 'ACTIVATED',
            activatedAt: '2026-12-23T08:30:00+07:00',
          ),
          // 4. Lịch sử: USED, EXPIRED, REFUNDED.
          _passJson(id: 'p-used', status: 'USED'),
          _passJson(id: 'p-expired', status: 'EXPIRED'),
          _passJson(id: 'p-refunded', status: 'REFUNDED'),
        ];

        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: const TicketsScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sắp tới / đang dùng'), findsOneWidget);
        expect(find.text('Lịch sử'), findsOneWidget);
        expect(find.text('Chưa kích hoạt'), findsNWidgets(2));
        expect(find.text('Đã kích hoạt'), findsOneWidget);
        expect(find.text('Đã sử dụng'), findsOneWidget);
        expect(find.text('Hết hạn'), findsOneWidget);
        expect(find.text('Hiệu lực đến 17:00 hôm nay'), findsOneWidget);

        // Chỉ đúng thẻ p-today có nút Kích hoạt.
        expect(
          find.byKey(const ValueKey('activate-ticket-p-today')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('activate-ticket-p-future')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('activate-ticket-p-active')),
          findsNothing,
        );

        // Cuộn xuống cuối danh sách để xác minh thẻ thứ 6 ("Đã hoàn tiền").
        await tester.scrollUntilVisible(
          find.text('Đã hoàn tiền'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Đã hoàn tiền'), findsOneWidget);

        // Ngoài giờ mở cửa (07:00 sáng cùng ngày 23/12) → ẩn luôn nút Kích hoạt.
        TicketsScreen.clock = () =>
            DateTime.parse('2026-12-23T07:00:00+07:00');
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: const TicketsScreen()),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activate-ticket-p-today')),
          findsNothing,
        );

        // Sát giờ đóng cửa (16:40 < 30 phút trước 17:00): bấm Kích hoạt hiện cảnh báo BR-17 và gửi MANUAL_APP.
        TicketsScreen.clock = () =>
            DateTime.parse('2026-12-23T16:40:00+07:00');
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: const TicketsScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('activate-ticket-p-today')));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Bắt đầu lượt tham quan Bảo tàng Huế? Vé có hiệu lực đến 17:00 hôm nay.',
          ),
          findsOneWidget,
        );
        expect(
          find.text('Địa điểm sắp đóng cửa, vé sẽ hết lượt lúc 17:00.'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('activation-confirm-button')),
        );
        await tester.pumpAndSettle();

        final activateReq = backend.requests.singleWhere(
          (r) =>
              r.method == 'POST' &&
              r.url.path.endsWith('/payments/passes/p-today/activate'),
        );
        expect(jsonDecode(activateReq.body), {'method': 'MANUAL_APP'});
      },
    );

    testWidgets(
      'kích hoạt qua beacon cổng (4.1 & 4.4): Để sau tạm hoãn 10 phút, xác nhận gửi method BEACON và mở khóa hiện vật ngay',
      (tester) async {
        final scan = BeaconScanController.instance;
        final source = _FakeBeaconSource();
        var now = DateTime.parse('2026-12-23T10:00:00+07:00');
        scan.clockForTest = () => now;
        scan.sourceForTest = source;
        BeaconRepository.instance = BeaconRepository(api: backend.api());
        ArtifactRepository.instance.setArtifactsForTest([
          Artifact.fromJson({'id': 'art-1', 'name': 'Trống đồng Đông Sơn'}),
        ]);

        backend.passes = [
          _passJson(
            id: 'p-gate',
            visitDate: '2026-12-23',
            validFrom: '2026-12-23T08:00:00+07:00',
            validUntil: '2026-12-23T17:00:00+07:00',
            status: 'NOT_ACTIVATED',
          ),
        ];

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

        final gateBeacon = HeardBeacon(
          identity: BeaconIdentity(
            proximityUuid: AppConfig.demoProximityUuid,
            major: 1,
            minor: 101,
          ),
          distanceMeters: 1.2,
          rssi: -58,
        );

        await scan.startScan();
        // Quét chạy ngay, danh sách vé + beacon cổng tải song song phía sau:
        // chờ tải xong rồi mới cho khách đi qua cổng.
        await scan.refreshEntranceWatch();
        source.emit([gateBeacon]);
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Bắt đầu lượt tham quan Bảo tàng Huế? Vé có hiệu lực đến 17:00 hôm nay.',
          ),
          findsOneWidget,
        );

        // Chọn "Để sau" → không hỏi lại trong 10 phút kế tiếp.
        await tester.tap(find.byKey(const ValueKey('activation-later-button')));
        await tester.pumpAndSettle();

        now = now.add(const Duration(minutes: 5));
        source.emit([gateBeacon]);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activation-confirm-button')),
          findsNothing,
        );

        // Qua 10 phút → hỏi lại; xác nhận kích hoạt → gửi method BEACON và mở khóa hiện vật ngay.
        now = now.add(const Duration(minutes: 6));
        source.emit([gateBeacon]);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activation-confirm-button')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('activation-confirm-button')),
        );
        await tester.pumpAndSettle();

        final activateReq = backend.requests.singleWhere(
          (r) =>
              r.method == 'POST' &&
              r.url.path.endsWith('/payments/passes/p-gate/activate'),
        );
        expect(jsonDecode(activateReq.body), {
          'method': 'BEACON',
          'beacon': {
            'proximityUuid': AppConfig.demoProximityUuid,
            'major': 1,
            'minor': 101,
          },
        });

        // Nhịp quét kế tiếp: hiện vật mở khóa ngay mà không cần khởi động lại app!
        source.emit([gateBeacon]);
        await tester.pumpAndSettle();
        expect(find.text('Trống đồng Đông Sơn'), findsWidgets);

        scan.stopScan();
        await tester.pump();
      },
    );

    testWidgets(
      'v1.1 mục 7.5: danh sách beacon cổng rỗng thì không tự hỏi kích hoạt, nút Kích hoạt thủ công vẫn còn',
      (tester) async {
        final scan = BeaconScanController.instance;
        final source = _FakeBeaconSource();
        final now = DateTime.parse('2026-12-23T10:00:00+07:00');
        scan.clockForTest = () => now;
        scan.sourceForTest = source;
        TicketsScreen.clock = () => now;
        BeaconRepository.instance = BeaconRepository(api: backend.api());
        backend.entranceBeacons = [];
        backend.passes = [
          _passJson(
            id: 'p-gate',
            visitDate: '2026-12-23',
            validFrom: '2026-12-23T08:00:00+07:00',
            validUntil: '2026-12-23T17:00:00+07:00',
            status: 'NOT_ACTIVATED',
          ),
        ];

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
        await scan.refreshEntranceWatch();
        source.emit([
          HeardBeacon(
            identity: BeaconIdentity(
              proximityUuid: AppConfig.demoProximityUuid,
              major: 1,
              minor: 101,
            ),
            distanceMeters: 1.2,
            rssi: -58,
          ),
        ]);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activation-confirm-button')),
          findsNothing,
        );
        expect(
          backend.requests.where((r) => r.url.path.endsWith('/activate')),
          isEmpty,
        );
        scan.stopScan();
        await tester.pump();

        // Màn Vé của tôi: vẫn có nút Kích hoạt thủ công.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: const TicketsScreen()),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activate-ticket-p-gate')),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'kích hoạt qua beacon cổng bị lỗi: báo lỗi, không bật lại hộp thoại ở mỗi nhịp quét, 1 phút sau mới hỏi lại',
      (tester) async {
        final scan = BeaconScanController.instance;
        final source = _FakeBeaconSource();
        var now = DateTime.parse('2026-12-23T10:00:00+07:00');
        scan.clockForTest = () => now;
        scan.sourceForTest = source;
        BeaconRepository.instance = BeaconRepository(api: backend.api());
        backend.passes = [
          _passJson(
            id: 'p-gate',
            visitDate: '2026-12-23',
            validFrom: '2026-12-23T08:00:00+07:00',
            validUntil: '2026-12-23T17:00:00+07:00',
            status: 'NOT_ACTIVATED',
          ),
        ];
        backend.activateResponse = _json({
          'status': 409,
          'code': 'BEACON_INVALID',
          'message': 'Beacon không hợp lệ.',
        }, 409);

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

        final gateBeacon = HeardBeacon(
          identity: BeaconIdentity(
            proximityUuid: AppConfig.demoProximityUuid,
            major: 1,
            minor: 101,
          ),
          distanceMeters: 1.2,
          rssi: -58,
        );
        await scan.startScan();
        await scan.refreshEntranceWatch();
        source.emit([gateBeacon]);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('activation-confirm-button')),
        );
        await tester.pumpAndSettle();

        // Nhịp quét ngay sau đó (và 30 giây sau): không bật lại hộp thoại.
        source.emit([gateBeacon]);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activation-confirm-button')),
          findsNothing,
        );
        now = now.add(const Duration(seconds: 30));
        source.emit([gateBeacon]);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activation-confirm-button')),
          findsNothing,
        );

        // Qua 1 phút → hỏi lại.
        now = now.add(const Duration(seconds: 31));
        source.emit([gateBeacon]);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activation-confirm-button')),
          findsOneWidget,
        );

        scan.stopScan();
        await tester.pump();
      },
    );
  });
}
