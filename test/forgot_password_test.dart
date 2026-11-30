import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smartheritage/screens/auth/forgot_password_screen.dart';
import 'package:smartheritage/screens/auth/login_screen.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/state/auth_state.dart';
import 'package:smartheritage/theme/app_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

/// Màn gốc push màn đăng nhập, để màn đăng nhập có chỗ pop về như trong app.
class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ElevatedButton(
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
      child: const Text('MỞ'),
    ),
  );
}

void main() {
  late AuthController original;
  late List<http.Request> requests;
  late bool resetFails;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    original = AuthController.instance;
    requests = [];
    resetFails = false;
    final api = ApiClient(
      baseUrl: 'http://test.local/api/v1',
      httpClient: MockClient((req) async {
        requests.add(req);
        final path = req.url.path;
        final body = req.body.isEmpty
            ? const <String, dynamic>{}
            : jsonDecode(req.body) as Map<String, dynamic>;
        final rejected = _json({'message': 'Invalid or expired code'}, 400);
        if (path.endsWith('/auth/password/forgot')) {
          return http.Response('', 204);
        }
        if (path.endsWith('/auth/password/verify-code')) {
          return body['otp'] == '123456' ? http.Response('', 204) : rejected;
        }
        if (path.endsWith('/auth/password/reset')) {
          return resetFails ? rejected : http.Response('', 204);
        }
        return _json({}, 404);
      }),
    );
    AuthController.instance = AuthController(api: api);
  });

  tearDown(() {
    AuthController.instance.resetForTest();
    AuthController.instance = original;
  });

  List<String> paths() =>
      requests.map((r) => r.url.path.split('/password/').last).toList();

  Future<void> openForgot(WidgetTester tester, {String email = ''}) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const _Home()),
    );
    await tester.tap(find.text('MỞ'));
    await tester.pumpAndSettle();
    if (email.isNotEmpty) {
      await tester.enterText(find.byType(TextFormField).first, email);
    }
    await tester.tap(find.text('Quên mật khẩu?'));
    await tester.pumpAndSettle();
  }

  Future<void> toCodeStep(WidgetTester tester) async {
    await openForgot(tester, email: 'it@gmail.com');
    await tester.tap(find.text('Gửi mã'));
    await tester.pumpAndSettle();
  }

  Future<void> toPasswordStep(WidgetTester tester) async {
    await toCodeStep(tester);
    await tester.enterText(find.byKey(const ValueKey('forgot-code')), '123456');
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
  }

  testWidgets('đủ ba bước rồi về màn đăng nhập, email điền sẵn', (
    tester,
  ) async {
    await openForgot(tester, email: 'it@gmail.com');
    expect(find.text('Quên mật khẩu'), findsOneWidget);
    // Lấy sẵn email đang gõ ở màn đăng nhập.
    expect(find.widgetWithText(TextFormField, 'it@gmail.com'), findsOneWidget);

    await tester.tap(find.text('Gửi mã'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập mã xác nhận'), findsOneWidget);
    expect(jsonDecode(requests.single.body), {'email': 'it@gmail.com'});

    // Thiếu số bị chặn ngay, không gọi mạng.
    await tester.enterText(find.byKey(const ValueKey('forgot-code')), '123');
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('Mã gồm 6 chữ số'), findsOneWidget);
    expect(requests, hasLength(1));

    // Mã sai: câu tiếng Việt thay cho lời nhắn tiếng Anh của backend.
    await tester.enterText(find.byKey(const ValueKey('forgot-code')), '000000');
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Mã không đúng hoặc đã hết hạn. Hãy kiểm tra lại hoặc gửi mã mới.',
      ),
      findsOneWidget,
    );
    expect(find.text('Nhập mã xác nhận'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('forgot-code')), '123456');
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('Đặt mật khẩu mới'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('forgot-password')),
      'matkhaumoi1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('forgot-confirm')),
      'matkhaumoi2',
    );
    await tester.tap(find.text('Đổi mật khẩu'));
    await tester.pumpAndSettle();
    expect(find.text('Mật khẩu nhập lại không khớp'), findsOneWidget);
    expect(requests, hasLength(3));

    await tester.enterText(
      find.byKey(const ValueKey('forgot-confirm')),
      'matkhaumoi1',
    );
    await tester.tap(find.text('Đổi mật khẩu'));
    await tester.pumpAndSettle();

    expect(paths(), ['forgot', 'verify-code', 'verify-code', 'reset']);
    expect(jsonDecode(requests.last.body), {
      'email': 'it@gmail.com',
      'otp': '123456',
      'newPassword': 'matkhaumoi1',
    });
    expect(find.byType(ForgotPasswordScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      find.text('Đã đổi mật khẩu. Hãy đăng nhập bằng mật khẩu mới.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextFormField, 'it@gmail.com'), findsOneWidget);
    // Không tự đăng nhập: backend đã thu hồi mọi phiên và không trả token.
    expect(AuthController.instance.isLoggedIn, isFalse);
  });

  testWidgets('mã hết hạn lúc đặt mật khẩu thì quay về bước nhập mã', (
    tester,
  ) async {
    resetFails = true;
    await toPasswordStep(tester);

    await tester.enterText(
      find.byKey(const ValueKey('forgot-password')),
      'matkhaumoi1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('forgot-confirm')),
      'matkhaumoi1',
    );
    await tester.tap(find.text('Đổi mật khẩu'));
    await tester.pumpAndSettle();

    expect(find.text('Nhập mã xác nhận'), findsOneWidget);
    // Gỡ màn để timer đếm ngược gửi lại mã được huỷ.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('gửi lại mã phải chờ 60 giây', (tester) async {
    await toCodeStep(tester);

    expect(find.text('Gửi lại mã sau 60 giây'), findsOneWidget);
    await tester.tap(find.text('Gửi lại mã sau 60 giây'));
    await tester.pumpAndSettle();
    expect(paths(), ['forgot']);

    await tester.pump(const Duration(seconds: 60));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gửi lại mã'));
    await tester.pumpAndSettle();
    expect(paths(), ['forgot', 'forgot']);
    expect(find.text('Đã gửi lại mã, hãy kiểm tra hộp thư'), findsOneWidget);
    expect(find.text('Gửi lại mã sau 60 giây'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nút back lùi từng bước, bước đầu mới rời màn', (tester) async {
    await toPasswordStep(tester);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Nhập mã xác nhận'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Quên mật khẩu'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    // Rời giữa chừng thì không có thông báo đổi mật khẩu.
    expect(
      find.text('Đã đổi mật khẩu. Hãy đăng nhập bằng mật khẩu mới.'),
      findsNothing,
    );
  });
}
