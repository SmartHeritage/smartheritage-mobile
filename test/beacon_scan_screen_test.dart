import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smartheritage/screens/auth/login_screen.dart';
import 'package:smartheritage/screens/scan/beacon_scan_screen.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/state/beacon_scan_state.dart';
import 'package:smartheritage/widgets/app_nav_bar.dart';
import 'package:smartheritage/widgets/scan_choice_sheet.dart';

void main() {
  final scan = BeaconScanController.instance;

  setUp(() {
    scan.stopScan();
    // Bật quét phải đăng nhập; trường hợp khách có test riêng ngay dưới.
    AuthController.instance.setTestSession();
  });
  tearDown(() {
    scan.stopScan();
    AuthController.instance.resetForTest();
  });

  testWidgets('khách bật quét thì phải đăng nhập, chưa quét gì', (
    tester,
  ) async {
    AuthController.instance.resetForTest();
    await tester.pumpWidget(
      const MaterialApp(home: BeaconScanScreen(autoStart: false)),
    );
    await tester.tap(find.bySemanticsLabel('Bật quét beacon'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(scan.isScanning, isFalse);
  });

  testWidgets('khách bấm nút quét thì phải đăng nhập, không mở bảng chọn', (
    tester,
  ) async {
    AuthController.instance.resetForTest();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showScanChoiceSheet(context),
            child: const Text('QUÉT'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('QUÉT'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Quét mã QR'), findsNothing);
  });

  testWidgets('nút Bluetooth giữa trang bật/tắt quét', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: BeaconScanScreen(autoStart: false)),
    );
    expect(find.text('Chạm để bắt đầu quét'), findsOneWidget);
    expect(find.byIcon(Icons.bluetooth), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Bật quét beacon'));
    // Sóng chạy lặp mãi nên không pumpAndSettle được.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(scan.isScanning, isTrue);
    expect(find.text('Đang dò beacon quanh bạn…'), findsOneWidget);
    expect(find.byIcon(Icons.bluetooth_searching), findsOneWidget);

    await tester.tap(find.text('Tắt quét'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(scan.isScanning, isFalse);
    expect(find.text('Chạm để bắt đầu quét'), findsOneWidget);
  });

  testWidgets('mở trang là tự bật quét', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: BeaconScanScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(scan.isScanning, isTrue);
    scan.stopScan();
    await tester.pump(const Duration(milliseconds: 300));
  });

  /// Vòng tròn của nút giữa thanh — trang quét nở ra từ đây.
  late GlobalKey anchor;
  setUp(() => anchor = GlobalKey());

  /// Thanh điều hướng như V2: nút giữa là nút quét beacon theo trạng thái quét.
  Widget navApp() => MaterialApp(
    home: Scaffold(
      body: const SizedBox.expand(),
      bottomNavigationBar: ListenableBuilder(
        listenable: scan,
        builder: (context, _) => AppNavBar(
          currentIndex: 0,
          onTap: (_) {},
          raiseCenter: true,
          centerButton: AppNavCenterButton(
            icon: scan.isScanning ? Icons.bluetooth_searching : Icons.bluetooth,
            label: scan.isScanning
                ? 'Đang quét beacon — chạm để tắt'
                : 'Quét beacon — đang tắt',
            active: scan.isScanning,
            anchorKey: anchor,
            onTap: () => tapBeaconNavButton(context, anchor: anchor),
          ),
          items: const [
            AppNavItem(
              icon: Icons.home_outlined,
              selectedIcon: Icons.home,
              label: 'Trang chủ',
            ),
            AppNavItem(
              icon: Icons.person_outline,
              selectedIcon: Icons.person,
              label: 'Tài khoản',
            ),
          ],
        ),
      ),
    ),
  );

  testWidgets(
    'nút giữa thanh: tắt thì icon Bluetooth, đang quét thì đổi icon + sóng lan',
    (tester) async {
      await tester.pumpWidget(navApp());
      expect(find.bySemanticsLabel('Quét beacon — đang tắt'), findsOneWidget);
      expect(find.byIcon(Icons.bluetooth), findsOneWidget);
      expect(find.byIcon(Icons.qr_code_scanner), findsNothing);

      await scan.startScan();
      // Sóng lan lặp mãi nên không pumpAndSettle được.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.bySemanticsLabel('Đang quét beacon — chạm để tắt'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.bluetooth_searching), findsOneWidget);

      scan.stopScan();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.bySemanticsLabel('Quét beacon — đang tắt'), findsOneWidget);
    },
  );

  /// Vòng cắt của hiệu ứng nở đang vẽ (null khi đã nở hết — thôi cắt).
  Rect? revealBounds(WidgetTester tester) {
    final clip = tester.widget<ClipPath>(
      find
          .ancestor(
            of: find.byType(BeaconScanScreen),
            matching: find.byType(ClipPath),
          )
          .last,
    );
    if (clip.clipBehavior == Clip.none) return null;
    return clip.clipper!.getClip(tester.view.physicalSize).getBounds();
  }

  testWidgets('bấm nút giữa: trang nở ra từ tâm nút, đóng thì co về đúng nút', (
    tester,
  ) async {
    await tester.pumpWidget(navApp());
    final button = tester.getCenter(
      find.bySemanticsLabel('Quét beacon — đang tắt'),
    );
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

    await tester.tap(find.bySemanticsLabel('Quét beacon — đang tắt'));
    await tester.pump(); // ensureLoggedIn (đã đăng nhập) → push
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    // Giữa chừng: vòng tròn tâm đúng tâm nút, chưa phủ hết màn hình.
    final mid = revealBounds(tester)!;
    expect((mid.center - button).distance, lessThan(1));
    expect(mid.width, greaterThan(64));
    expect(mid.width, lessThan(screen.height * 2));

    await tester.pump(const Duration(milliseconds: 600));
    // Nở hết: thôi cắt, trang đứng yên đủ cỡ.
    expect(revealBounds(tester), isNull);
    expect(tester.getTopLeft(find.byType(BeaconScanScreen)).dy, 0);
    // Trang kiểu hộp thoại toàn màn: nút × thay nút ←.
    expect(find.byType(CloseButton), findsOneWidget);
    // Mở trang là tự bật quét.
    expect(scan.isScanning, isTrue);

    await tester.tap(find.byType(CloseButton));
    await tester.pump();
    // Gần cuối lần đóng (480 ms): vòng đã co nhỏ hơn lúc giữa lần mở.
    await tester.pump(const Duration(milliseconds: 420));
    // Đang co lại về đúng nút.
    final closing = revealBounds(tester)!;
    expect((closing.center - button).distance, lessThan(1));
    expect(closing.width, lessThan(mid.width));

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(BeaconScanScreen), findsNothing);
    // Về lại thanh: nút báo đang quét.
    expect(
      find.bySemanticsLabel('Đang quét beacon — chạm để tắt'),
      findsOneWidget,
    );
    scan.stopScan();
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('khách bấm nút giữa thì phải đăng nhập, không mở trang quét', (
    tester,
  ) async {
    AuthController.instance.resetForTest();
    await tester.pumpWidget(navApp());
    await tester.tap(find.bySemanticsLabel('Quét beacon — đang tắt'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(BeaconScanScreen), findsNothing);
  });

  testWidgets('đang quét mà bấm nút giữa thì tắt luôn, không mở trang quét', (
    tester,
  ) async {
    await tester.pumpWidget(navApp());
    await scan.startScan();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.bySemanticsLabel('Đang quét beacon — chạm để tắt'),
      findsOneWidget,
    );

    await tester.tap(find.bySemanticsLabel('Đang quét beacon — chạm để tắt'));
    await tester.pump();
    // Giữa hiệu ứng tắt (nút nhún + sóng thu vào).
    await tester.pump(const Duration(milliseconds: 200));
    expect(scan.isScanning, isFalse);
    expect(find.byType(BeaconScanScreen), findsNothing);

    // Hiệu ứng chạy một lần rồi thôi — không còn gì lặp nên settle được.
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Quét beacon — đang tắt'), findsOneWidget);
    expect(find.byIcon(Icons.bluetooth), findsOneWidget);
  });
}
