import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smartheritage/config.dart';
import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/data/mock_data.dart';
import 'package:smartheritage/data/news_repository.dart';
import 'package:smartheritage/data/ticket_repository.dart';
import 'package:smartheritage/screens/auth/login_screen.dart';
import 'package:smartheritage/screens/home/home_screen.dart';
import 'package:smartheritage/screens/home/home_screen_v2.dart';
import 'package:smartheritage/screens/main_shell.dart';
import 'package:smartheritage/screens/tickets/tickets_screen.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/state/beacon_scan_state.dart';
import 'package:smartheritage/theme/app_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

/// Backend giả trả rỗng cho mọi route — không đụng mạng thật.
ApiClient _quietApi() => ApiClient(
  baseUrl: 'http://test.local/api/v1',
  httpClient: MockClient((_) async => _json(const [])),
);

void main() {
  group('cấu hình mặc định (không --dart-define)', () {
    test('HOME_V2 mặc định BẬT', () {
      expect(AppConfig.homeV2, isTrue);
    });

    test('beacon nhiều hiện vật luôn hỏi khách, có báo "cần vé"', () {
      expect(BeaconScanController.askToChoose, isTrue);
      expect(BeaconScanController.detectTicketRequired, isTrue);
    });

    test('MainShell() mặc định là V2, bản cũ phải tắt tường minh', () {
      expect(const MainShell().homeV2, isTrue);
      expect(const MainShell(homeV2: false).homeV2, isFalse);
    });
  });

  group('khung app', () {
    late ArtifactRepository originalCatalog;
    late TicketRepository originalTickets;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      originalCatalog = ArtifactRepository.instance;
      originalTickets = TicketRepository.instance;
      ArtifactRepository.instance = ArtifactRepository(api: _quietApi());
      TicketRepository.instance = TicketRepository(api: _quietApi());
    });

    tearDown(() {
      ArtifactRepository.instance = originalCatalog;
      TicketRepository.instance = originalTickets;
      AuthController.instance.resetForTest();
      BeaconScanController.instance.stopScan();
    });

    Future<void> pumpShell(WidgetTester tester, Widget shell) async {
      tester.view.physicalSize = const Size(800 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: shell));
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('TC_SYNC_05: resume refreshes both catalog and news', (tester) async {
      final originalNews = NewsRepository.instance;
      addTearDown(() => NewsRepository.instance = originalNews);
      final paths = <String>[];
      final api = ApiClient(
        baseUrl: 'http://test.local/api/v1',
        httpClient: MockClient((req) async {
          paths.add(req.url.path);
          if (req.url.path.endsWith('/blogs')) return _json({'items': [], 'total': 0});
          return _json([]);
        }),
      );
      ArtifactRepository.instance = ArtifactRepository(api: api)..setArtifactsForTest([]);
      NewsRepository.instance = NewsRepository(api: api);
      await pumpShell(tester, const MainShell());
      await tester.pump(const Duration(milliseconds: 500));
      paths.clear();
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(paths, contains('/api/v1/artifacts'));
      expect(paths, contains('/api/v1/blogs'));
    });

    testWidgets('MainShell() dựng trang chủ V2, tab Thông báo, không sidebar', (
      tester,
    ) async {
      await pumpShell(tester, const MainShell());

      expect(find.byType(HomeScreenV2), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.bySemanticsLabel('Trang chủ'), findsWidgets);
      expect(find.bySemanticsLabel('Thông báo'), findsWidgets);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.drawer, isNull);
      // Tìm kiếm của V1 đã mang sang V2.
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('MainShell(homeV2: false) vẫn dựng được bản V1 cũ', (
      tester,
    ) async {
      await pumpShell(tester, const MainShell(homeV2: false));

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(HomeScreenV2), findsNothing);
    });

    testWidgets('Vé tham quan có ngay trong bản mặc định — khách thì đăng nhập',
        (tester) async {
      await pumpShell(tester, const MainShell());

      await tester.tap(find.text('Mở khoá đầy đủ'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('Vé tham quan: đã đăng nhập thì mở thẳng danh sách vé', (
      tester,
    ) async {
      AuthController.instance.setTestSession();
      await pumpShell(tester, const MainShell());

      await tester.tap(find.text('Mở khoá đầy đủ'));
      await tester.pumpAndSettle();
      expect(find.byType(TicketsScreen), findsOneWidget);
    });

    testWidgets('mở từ thông báo beacon với id lạ: báo không tìm thấy, không '
        'mở nhầm hiện vật khác', (tester) async {
      ArtifactRepository.instance.setArtifactsForTest(MockData.artifacts);
      await pumpShell(tester, const MainShell(beaconArtifactId: 'gone-id'));
      await tester.pumpAndSettle();

      expect(find.byType(BeaconDetectedSheet), findsNothing);
      expect(
        find.textContaining('Không tìm thấy hiện vật này'),
        findsOneWidget,
      );
    });

    testWidgets('mở từ thông báo beacon với id có thật thì hiện sheet', (
      tester,
    ) async {
      ArtifactRepository.instance.setArtifactsForTest(MockData.artifacts);
      await pumpShell(
        tester,
        MainShell(beaconArtifactId: MockData.artifacts[1].id),
      );
      await tester.pumpAndSettle();

      final sheet = tester.widget<BeaconDetectedSheet>(
        find.byType(BeaconDetectedSheet),
      );
      expect(sheet.artifact.id, MockData.artifacts[1].id);
    });
  });
}
