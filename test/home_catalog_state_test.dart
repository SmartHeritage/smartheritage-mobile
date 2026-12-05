import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smartheritage/data/artifact_repository.dart';
import 'package:smartheritage/screens/home/home_screen_v2.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/theme/app_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _artifact(String id, String name, {String era = ''}) => {
  'id': id,
  'name': name,
  'era': era,
};

/// Backend `GET /artifacts` có thể bật lỗi / đổi danh sách giữa chừng.
class _Catalog {
  List<Map<String, dynamic>> artifacts = [];
  int? failStatus;
  bool offline = false;
  int calls = 0;

  ArtifactRepository repo() => ArtifactRepository(
    api: ApiClient(
      baseUrl: 'http://test.local/api/v1',
      httpClient: MockClient((req) async {
        if (!req.url.path.endsWith('/artifacts')) return _json(const []);
        calls++;
        if (offline) throw const SocketException('offline');
        if (failStatus != null) {
          return _json({'message': 'boom'}, failStatus!);
        }
        return _json(artifacts);
      }),
    ),
  );
}

void main() {
  late ArtifactRepository original;
  late _Catalog backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    original = ArtifactRepository.instance;
    backend = _Catalog();
    ArtifactRepository.instance = backend.repo();
  });

  tearDown(() => ArtifactRepository.instance = original);

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800 * 3, 1800 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: HomeScreenV2()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('lỗi lần đầu: hiện lỗi + Thử lại; thử lại được thì có dữ liệu', (
    tester,
  ) async {
    backend.failStatus = 500;
    await ArtifactRepository.instance.refresh();
    await pumpHome(tester);

    expect(find.text('Không tải được danh sách hiện vật.'), findsOneWidget);
    expect(find.text('Nổi bật'), findsOneWidget);
    // Không có hiện vật mock nào lọt ra.
    expect(find.text('Trống đồng Đông Sơn'), findsNothing);

    backend
      ..failStatus = null
      ..artifacts = [_artifact('u1', 'Bia Tiến sĩ')];
    await tester.tap(find.byKey(const ValueKey('catalog-retry')));
    await tester.pump();
    await tester.pump();

    expect(backend.calls, 2);
    expect(find.text('Không tải được danh sách hiện vật.'), findsNothing);
    expect(find.text('Bia Tiến sĩ'), findsOneWidget);
  });

  testWidgets('mất mạng lần đầu: cùng ô lỗi, không mock', (tester) async {
    backend.offline = true;
    await ArtifactRepository.instance.refresh();
    await pumpHome(tester);

    expect(find.text('Không tải được danh sách hiện vật.'), findsOneWidget);
    expect(find.byKey(const ValueKey('catalog-retry')), findsOneWidget);
  });

  testWidgets('backend chưa có hiện vật: hiện trạng thái rỗng', (tester) async {
    await ArtifactRepository.instance.refresh();
    await pumpHome(tester);

    expect(ArtifactRepository.instance.status, ArtifactLoadStatus.empty);
    expect(find.text('Chưa có hiện vật nào được công bố.'), findsOneWidget);
    expect(find.byKey(const ValueKey('catalog-retry')), findsNothing);
  });

  testWidgets('tải lại hỏng khi đã có dữ liệu: giữ danh sách + dải báo cũ', (
    tester,
  ) async {
    backend.artifacts = [_artifact('u1', 'Bia Tiến sĩ')];
    await ArtifactRepository.instance.refresh();
    backend.failStatus = 503;
    await ArtifactRepository.instance.refresh();
    await pumpHome(tester);

    expect(find.text('Bia Tiến sĩ'), findsOneWidget);
    expect(
      find.text(
        'Không cập nhật được danh sách — đang xem dữ liệu đã tải trước đó.',
      ),
      findsOneWidget,
    );
    expect(find.text('Không tải được danh sách hiện vật.'), findsNothing);
  });

  group('tìm kiếm (mang từ V1 sang)', () {
    setUp(() {
      backend.artifacts = [
        _artifact('u1', 'Trống đồng Đông Sơn', era: 'Văn hoá Đông Sơn'),
        _artifact('u2', 'Ấn vàng triều Nguyễn', era: 'Triều Nguyễn'),
      ];
    });

    testWidgets('lọc theo tên/thời kỳ, không phân biệt hoa thường', (
      tester,
    ) async {
      await ArtifactRepository.instance.refresh();
      await pumpHome(tester);

      await tester.enterText(find.byType(TextField), 'TRIỀU NGUYỄN');
      await tester.pumpAndSettle();

      expect(find.text('Kết quả tìm kiếm (1)'), findsOneWidget);
      expect(find.text('Ấn vàng triều Nguyễn'), findsOneWidget);
      expect(find.text('Trống đồng Đông Sơn'), findsNothing);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('Kết quả tìm kiếm (1)'), findsNothing);
      expect(find.text('Nổi bật'), findsOneWidget);
    });

    testWidgets('không có kết quả thì hiện thông báo', (tester) async {
      await ArtifactRepository.instance.refresh();
      await pumpHome(tester);

      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pumpAndSettle();

      expect(find.text('Kết quả tìm kiếm (0)'), findsOneWidget);
      expect(find.text('Không tìm thấy hiện vật'), findsOneWidget);
    });

    testWidgets('danh mục lỗi: tìm kiếm cũng báo lỗi + Thử lại', (
      tester,
    ) async {
      backend.failStatus = 500;
      await ArtifactRepository.instance.refresh();
      await pumpHome(tester);

      await tester.enterText(find.byType(TextField), 'trống');
      await tester.pumpAndSettle();

      expect(find.text('Không tải được danh sách hiện vật.'), findsOneWidget);
      expect(find.byKey(const ValueKey('catalog-retry')), findsOneWidget);
    });
  });
}
