import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/attraction.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/data/qr_scan_repository.dart';
import 'package:smartheritage/data/review_repository.dart';
import 'package:smartheritage/data/ticket_repository.dart';
import 'package:smartheritage/screens/artifact/artifact_detail_screen.dart';
import 'package:smartheritage/screens/auth/login_screen.dart';
import 'package:smartheritage/screens/scan/qr_artifact_flow.dart';
import 'package:smartheritage/screens/tickets/ticket_purchase_screen.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/theme/app_theme.dart';
import 'package:smartheritage/widgets/ticket_required_sheet.dart';

const _base = 'http://test.local/api/v1';
const _id = '3f2a9c1e-5b7d-4e8f-9a0b-1c2d3e4f5a6b';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

/// Bản hiện vật `POST /scans/qr` trả (cùng view `GET /artifacts/:id`).
Map<String, dynamic> _view() => {
  'id': _id,
  'name': 'Ấn vàng (bản backend)',
  'era': 'Triều Nguyễn',
  'attractionId': 'attr-1',
  'status': 'PUBLISHED',
  'shortIntro': 'Giới thiệu từ backend.',
  'description': 'Mô tả.',
  'audioUrl': null,
};

/// Backend giả của nhánh QR: mỗi lần gọi trả phản hồi kế tiếp trong [replies].
class _QrBackend {
  _QrBackend(this.replies);

  final List<http.Response Function()> replies;
  final requests = <http.Request>[];

  ApiClient api() => ApiClient(
    baseUrl: _base,
    httpClient: MockClient((req) async {
      requests.add(req);
      final next = replies.length > 1 ? replies.removeAt(0) : replies.first;
      return next();
    }),
  );
}

/// Mọi request khác (ảnh hiện vật, đánh giá, vé…) trả rỗng — không đụng mạng.
ApiClient _quietApi() => ApiClient(
  baseUrl: _base,
  httpClient: MockClient((req) async {
    final path = req.url.path;
    if (path.endsWith('/payments/packages')) {
      return _json([
        {
          'id': 'pkg-1',
          'tourismAreaId': req.url.queryParameters['tourismAreaId'],
          'name': 'Vé',
          'amount': 50000,
          'currency': 'VND',
          'status': 'ACTIVE',
        },
      ]);
    }
    return _json(const []);
  }),
);

void main() {
  late ArtifactRepository originalCatalog;
  late TicketRepository originalTickets;
  late _QrBackend backend;
  late QrFlowOutcome? outcome;

  void useBackend(List<http.Response Function()> replies) {
    backend = _QrBackend(replies);
    QrScanRepository.instance = QrScanRepository(api: backend.api());
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    outcome = null;
    originalCatalog = ArtifactRepository.instance;
    originalTickets = TicketRepository.instance;
    final catalog = ArtifactRepository(api: _quietApi())
      ..setArtifactsForTest(
        [
          Artifact.fromJson({
            'id': _id,
            'name': 'Ấn vàng (danh mục)',
            'attractionId': 'attr-1',
          }),
        ],
        attractions: const [
          Attraction(id: 'attr-1', name: 'Điện Kính Thiên', tourismAreaId: 'area-1'),
        ],
        areas: const [
          TourismArea(id: 'area-1', name: 'Hoàng thành'),
          TourismArea(id: 'area-2', name: 'Bảo tàng Huế'),
        ],
      );
    ArtifactRepository.instance = catalog;
    TicketRepository.instance = TicketRepository(api: _quietApi());
    ReviewRepository.instance = ReviewRepository(api: _quietApi());
    TicketPurchaseScreen.openUrl = (_) async => true;
    AuthController.instance.setTestSession();
  });

  tearDown(() {
    ArtifactRepository.instance = originalCatalog;
    TicketRepository.instance = originalTickets;
    ReviewRepository.instance = ReviewRepository();
    AuthController.instance.resetForTest();
  });

  Future<void> scan(WidgetTester tester, String raw) async {
    tester.view.physicalSize = const Size(800 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  outcome = await openArtifactFromQr(context, raw);
                },
                child: const Text('scan'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('scan'));
    await tester.pump();
    await tester.pump();
  }

  List<http.Request> qrCalls() =>
      backend.requests.where((r) => r.url.path.endsWith('/scans/qr')).toList();

  group('QR hiện vật → POST /scans/qr', () {
    testWidgets('thành công (201): gửi đúng id rồi mở bản backend trả về', (
      tester,
    ) async {
      useBackend([
        () => _json({'created': true, 'artifactId': _id, 'artifact': _view()}, 201),
      ]);
      await scan(tester, 'smartheritage://artifact/$_id');

      expect(outcome, QrFlowOutcome.opened);
      expect(qrCalls(), hasLength(1));
      expect(qrCalls().single.method, 'POST');
      expect(jsonDecode(qrCalls().single.body), {'artifactId': _id});
      expect(find.byType(ArtifactDetailScreen), findsOneWidget);
      final screen = tester.widget<ArtifactDetailScreen>(
        find.byType(ArtifactDetailScreen),
      );
      expect(screen.artifact.id, _id);
      expect(screen.artifact.name, 'Ấn vàng (bản backend)');
      // Tên điểm tham quan ghép từ danh mục.
      expect(screen.artifact.zone, 'Điện Kính Thiên');
    });

    testWidgets('lặp lại trong ngày (200) cũng mở; kèm ?language=', (
      tester,
    ) async {
      ArtifactRepository.instance.language = 'en';
      useBackend([
        () => _json({'created': false, 'artifactId': _id, 'artifact': _view()}),
      ]);
      await scan(tester, 'smartheritage://artifacts/$_id');

      expect(outcome, QrFlowOutcome.opened);
      expect(qrCalls().single.url.queryParameters['language'], 'en');
      expect(find.byType(ArtifactDetailScreen), findsOneWidget);
    });

    testWidgets('403 chưa có vé: mời mua vé đúng địa điểm, không mở hiện vật', (
      tester,
    ) async {
      useBackend([
        () => _json({
          'status': 403,
          'message': 'An ACTIVE SitePass is required for this experience',
        }, 403),
      ]);
      await scan(tester, _id);
      await tester.pumpAndSettle();

      expect(find.byType(TicketRequiredSheet), findsOneWidget);
      expect(find.byType(ArtifactDetailScreen), findsNothing);

      await tester.tap(find.text('Mở khoá đầy đủ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final purchase = tester.widget<TicketPurchaseScreen>(
        find.byType(TicketPurchaseScreen),
      );
      // Địa điểm của hiện vật (attr-1 → area-1).
      expect(purchase.area.id, 'area-1');
      expect(find.byType(ArtifactDetailScreen), findsNothing);
    });

    testWidgets(
      '403 dù có vé ở địa điểm KHÁC: backend quyết, app vẫn mời mua vé đúng '
      'địa điểm của hiện vật',
      (tester) async {
        // Tài khoản có vé area-2 nhưng hiện vật thuộc area-1: backend trả 403.
        // App không tự suy luận quyền từ vé đang có — chỉ theo backend.
        useBackend([
          () => _json({
            'status': 403,
            'message': 'An ACTIVE SitePass is required for this experience',
          }, 403),
        ]);
        await scan(tester, 'smartheritage://artifact/$_id');
        await tester.pumpAndSettle();

        expect(find.byType(TicketRequiredSheet), findsOneWidget);
        await tester.tap(find.text('Mở khoá đầy đủ'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          tester
              .widget<TicketPurchaseScreen>(find.byType(TicketPurchaseScreen))
              .area
              .id,
          'area-1',
        );
      },
    );

    testWidgets('403 rồi "Để sau": về lại, không mở gì', (tester) async {
      useBackend([
        () => _json({'status': 403, 'message': 'SitePass'}, 403),
      ]);
      await scan(tester, _id);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();

      expect(outcome, QrFlowOutcome.ticketRequired);
      expect(find.byType(ArtifactDetailScreen), findsNothing);
      expect(find.byType(TicketPurchaseScreen), findsNothing);
    });

    testWidgets('404: báo không tìm thấy, không mở hiện vật', (tester) async {
      useBackend([
        () => _json({'status': 404, 'message': 'Artifact x not found'}, 404),
      ]);
      await scan(tester, _id);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Mã QR này trỏ tới hiện vật không tồn tại hoặc chưa được công bố.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Quét mã khác'));
      await tester.pumpAndSettle();
      expect(outcome, QrFlowOutcome.notFound);
      expect(find.byType(ArtifactDetailScreen), findsNothing);
    });

    testWidgets('mã lạ: không gọi backend, không mở gì', (tester) async {
      useBackend([() => _json({})]);
      for (final raw in const [
        'https://example.com/promo',
        'smartheritage://artifact/a1',
        '',
      ]) {
        await scan(tester, raw);
        expect(outcome, QrFlowOutcome.invalid, reason: raw);
      }
      expect(backend.requests, isEmpty);
      expect(find.byType(ArtifactDetailScreen), findsNothing);
    });

    testWidgets('khách chưa đăng nhập: mở màn đăng nhập, huỷ thì không gọi', (
      tester,
    ) async {
      AuthController.instance.resetForTest();
      useBackend([
        () => _json({'created': true, 'artifactId': _id, 'artifact': _view()}, 201),
      ]);
      await scan(tester, 'smartheritage://artifact/$_id');
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(backend.requests, isEmpty);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(outcome, QrFlowOutcome.loginCancelled);
      expect(backend.requests, isEmpty);
      expect(find.byType(ArtifactDetailScreen), findsNothing);
    });

    testWidgets('401 (phiên hỏng): mời đăng nhập lại, không mở hiện vật', (
      tester,
    ) async {
      useBackend([
        () => _json({'status': 401, 'message': 'Unauthorized'}, 401),
      ]);
      await scan(tester, _id);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(ArtifactDetailScreen), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(outcome, QrFlowOutcome.loginCancelled);
    });

    testWidgets('mất mạng: báo lỗi kèm Thử lại; thử lại thành công thì mở', (
      tester,
    ) async {
      useBackend([
        () => throw http.ClientException('down'),
        () => _json({'created': true, 'artifactId': _id, 'artifact': _view()}, 201),
      ]);
      await scan(tester, _id);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Không kết nối được máy chủ để kiểm tra mã QR'),
        findsOneWidget,
      );
      expect(find.byType(ArtifactDetailScreen), findsNothing);

      await tester.tap(find.text('Thử lại'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(qrCalls(), hasLength(2));
      expect(outcome, QrFlowOutcome.opened);
      expect(find.byType(ArtifactDetailScreen), findsOneWidget);
    });

    testWidgets('5xx: báo lỗi máy chủ; "Quét mã khác" thì thôi', (tester) async {
      useBackend([
        () => _json({'status': 500, 'message': 'Internal Server Error'}, 500),
      ]);
      await scan(tester, _id);
      await tester.pumpAndSettle();

      expect(find.textContaining('Máy chủ đang gặp sự cố'), findsOneWidget);
      await tester.tap(find.text('Quét mã khác'));
      await tester.pumpAndSettle();
      expect(outcome, QrFlowOutcome.failed);
      expect(find.byType(ArtifactDetailScreen), findsNothing);
    });

    testWidgets('phản hồi 200 sai shape: coi như lỗi, không mở', (tester) async {
      useBackend([() => _json({'created': true})]);
      await scan(tester, _id);
      await tester.pumpAndSettle();

      expect(find.byType(ArtifactDetailScreen), findsNothing);
      await tester.tap(find.text('Quét mã khác'));
      await tester.pumpAndSettle();
      expect(outcome, QrFlowOutcome.failed);
    });
  });
}
