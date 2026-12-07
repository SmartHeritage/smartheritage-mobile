import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/attraction.dart';
import 'package:smartheritage/data/ticket_repository.dart';
import 'package:smartheritage/screens/tickets/ticket_purchase_screen.dart';
import 'package:smartheritage/screens/tickets/tickets_screen.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/auth_state.dart';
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

Map<String, dynamic> _order(String status, {String? payUrl = _payUrl}) => {
  'id': _orderId,
  'tourismAreaId': 'hue',
  'packageName': 'Vé người lớn',
  'amount': 50000,
  'currency': 'VND',
  'status': status,
  'payUrl': payUrl,
  'initializationError': null,
};

Map<String, dynamic> _pass(String areaId) => {
  'id': 'pass-$areaId',
  'tourismAreaId': areaId,
  'status': 'ACTIVE',
  'activatedAt': '2026-11-30T03:00:00.000Z',
  'expiresAt': null,
};

/// Backend giả có trạng thái: mua xong (đơn PAID) thì `/passes` có vé.
class _Backend {
  final requests = <http.Request>[];
  Set<String> selling = {'hue'};
  Set<String> owned = {};
  String orderStatus = 'PENDING';
  http.Response? createResponse;

  ApiClient api() => ApiClient(
    baseUrl: _base,
    httpClient: MockClient((req) async {
      requests.add(req);
      final path = req.url.path.replaceFirst('/api/v1', '');
      if (path == '/tourism-areas') {
        return _json([
          {'id': 'hue', 'name': 'Bảo tàng Huế'},
          {'id': 'hn', 'name': 'Hoàng thành'},
          {'id': 'fpt', 'name': 'Đại học FPT'},
        ]);
      }
      if (path == '/payments/packages') {
        final area = req.url.queryParameters['tourismAreaId']!;
        return _json(selling.contains(area) ? [_package(area)] : []);
      }
      if (path == '/payments/passes') {
        return _json([for (final a in owned) _pass(a)]);
      }
      if (path == '/payments/orders' && req.method == 'POST') {
        return createResponse ?? _json(_order('PENDING'), 201);
      }
      if (path == '/payments/orders/$_orderId/cancel' && req.method == 'POST') {
        createResponse = null; // đơn treo đã huỷ: lần tạo sau ra link bình thường
        return _json(_order('CANCELLED', payUrl: null));
      }
      if (path == '/payments/orders/$_orderId') {
        if (orderStatus == 'PAID') owned.add('hue');
        return _json(_order(orderStatus));
      }
      return _json(const []);
    }),
  );
}

void main() {
  late _Backend backend;
  late List<Uri> opened;
  late TicketRepository originalRepo;

  setUp(() {
    backend = _Backend();
    opened = [];
    originalRepo = TicketRepository.instance;
    TicketRepository.instance = TicketRepository(api: backend.api());
    TicketPurchaseScreen.openUrl = (url) async {
      opened.add(url);
      return true;
    };
    TicketPurchaseScreen.pollInterval = const Duration(seconds: 1);
    AuthController.instance.setTestSession();
  });

  tearDown(() {
    TicketRepository.instance = originalRepo;
    AuthController.instance.resetForTest();
  });

  Future<void> openPurchase(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const TicketPurchaseScreen(area: _hue),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Khi đang chờ thanh toán có vòng quay chạy mãi nên pumpAndSettle không
  /// dừng — đẩy vài khung cho request giả và snackbar xong.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Gỡ màn để huỷ timer hỏi đơn.
  Future<void> close(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('mua vé: tạo đơn kèm Idempotency-Key, mở Pay2S, PAID thì có vé', (
    tester,
  ) async {
    await openPurchase(tester);
    expect(find.text('Vé người lớn'), findsOneWidget);
    expect(find.text('Vào cửa cả ngày'), findsOneWidget);

    await tester.tap(find.textContaining('Thanh toán 50.000'));
    await settle(tester);

    final create = backend.requests.singleWhere(
      (r) => r.method == 'POST' && r.url.path.endsWith('/payments/orders'),
    );
    expect(jsonDecode(create.body), {'tourismAreaId': 'hue'});
    expect(
      create.headers['Idempotency-Key'],
      matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4')),
    );
    expect(opened, [Uri.parse(_payUrl)]);
    expect(find.text('Đang chờ thanh toán'), findsOneWidget);

    // Còn PENDING: nhịp hỏi không đổi gì.
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.text('Đang chờ thanh toán'), findsOneWidget);

    backend.orderStatus = 'PAID';
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.text('Bạn đã có gói đầy đủ'), findsOneWidget);
    expect(find.text('Không có hạn sử dụng'), findsOneWidget);
    expect(find.textContaining('Thanh toán 50.000'), findsNothing);
    await close(tester);
  });

  testWidgets('đã có đơn chờ (409) thì lấy lại đơn đó để trả tiếp', (
    tester,
  ) async {
    backend.createResponse = _json({
      'message':
          'A PENDING PaymentOrder already exists for this site ($_orderId)',
    }, 409);
    await openPurchase(tester);
    await tester.tap(find.textContaining('Thanh toán 50.000'));
    await settle(tester);

    expect(
      backend.requests.any(
        (r) => r.method == 'GET' && r.url.path.endsWith('/orders/$_orderId'),
      ),
      isTrue,
    );
    expect(opened, [Uri.parse(_payUrl)]);
    expect(find.text('Đang chờ thanh toán'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Pay2S tắt (503) báo mua tại quầy, vẫn ở màn mua', (
    tester,
  ) async {
    backend.createResponse = _json({
      'status': 503,
      'code': 'PAY2S_DISABLED',
      'message': 'Pay2S payment is disabled',
    }, 503);
    await openPurchase(tester);
    await tester.tap(find.textContaining('Thanh toán 50.000'));
    await settle(tester);

    expect(find.textContaining('chưa mở thanh toán trực tuyến cho gói đầy đủ'), findsOneWidget);
    expect(opened, isEmpty);
    expect(find.textContaining('Thanh toán 50.000'), findsOneWidget);
    await close(tester);
  });

  testWidgets('đơn bị huỷ thì báo và cho mua lại bằng khoá mới', (
    tester,
  ) async {
    await openPurchase(tester);
    await tester.tap(find.textContaining('Thanh toán 50.000'));
    await settle(tester);
    backend.orderStatus = 'CANCELLED';
    await tester.tap(find.text('Tôi đã thanh toán — kiểm tra lại'));
    await settle(tester);

    expect(find.textContaining('đã bị huỷ'), findsOneWidget);
    await tester.tap(find.textContaining('Thanh toán 50.000'));
    await settle(tester);
    final keys = backend.requests
        .where((r) => r.method == 'POST')
        .map((r) => r.headers['Idempotency-Key'])
        .toList();
    expect(keys, hasLength(2));
    expect(keys[0], isNot(keys[1]));
    await close(tester);
  });

  testWidgets('đơn treo không có link: huỷ đơn rồi tạo đơn mới (QA TC_PAY_04)', (
    tester,
  ) async {
    backend.createResponse = _json({
      ..._order('PENDING', payUrl: null),
      'initializationError': {'code': 'PAY2S_CREATE_REJECTED', 'message': 'x'},
    });
    await openPurchase(tester);
    await tester.tap(find.textContaining('Thanh toán 50.000'));
    await settle(tester);

    expect(find.textContaining('Hãy huỷ đơn này'), findsOneWidget);
    expect(opened, isEmpty);

    await tester.tap(find.byKey(const ValueKey('cancel-stuck-order')));
    await settle(tester);

    expect(
      backend.requests.any(
        (r) => r.method == 'POST' && r.url.path.endsWith('/orders/$_orderId/cancel'),
      ),
      isTrue,
    );
    final creates = backend.requests.where(
      (r) => r.method == 'POST' && r.url.path.endsWith('/payments/orders'),
    ).toList();
    expect(creates, hasLength(2));
    expect(creates[0].headers['Idempotency-Key'], isNot(creates[1].headers['Idempotency-Key']));
    expect(opened, [Uri.parse(_payUrl)]);
    expect(find.text('Đang chờ thanh toán'), findsOneWidget);
    await close(tester);
  });

  test('PaymentOrder.isStuck: PENDING không có link là treo, có link thì không', () {
    expect(PaymentOrder.fromJson(_order('PENDING', payUrl: null)).isStuck, isTrue);
    expect(PaymentOrder.fromJson(_order('PENDING')).isStuck, isFalse);
    expect(PaymentOrder.fromJson(_order('CANCELLED', payUrl: null)).isStuck, isFalse);
  });

  testWidgets('địa điểm không bán vé thì báo miễn phí', (tester) async {
    backend.selling = {};
    await openPurchase(tester);
    expect(find.textContaining('Địa điểm này miễn phí'), findsOneWidget);
    expect(find.textContaining('Thanh toán'), findsNothing);
    await close(tester);
  });

  testWidgets(
    'danh sách: địa điểm bán vé lên trước, ghi giá / đã có vé / miễn phí',
    (tester) async {
      final originalCatalog = ArtifactRepository.instance;
      addTearDown(() => ArtifactRepository.instance = originalCatalog);
      final catalog = ArtifactRepository(api: backend.api());
      await tester.runAsync(catalog.refresh);
      ArtifactRepository.instance = catalog;
      backend.selling = {'hue', 'hn'};
      backend.owned = {'hn'};

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const TicketsScreen()),
      );
      await tester.pumpAndSettle();

      double top(String name) => tester.getTopLeft(find.text(name)).dy;
      expect(top('Bảo tàng Huế'), lessThan(top('Đại học FPT')));
      expect(top('Hoàng thành'), lessThan(top('Đại học FPT')));
      expect(find.text('50.000 ₫'), findsOneWidget);
      expect(find.text('Đã mở khoá'), findsOneWidget);
      expect(find.text('Miễn phí'), findsOneWidget);
    },
  );
}
