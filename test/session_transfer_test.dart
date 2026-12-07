import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartheritage/data/favorite_repository.dart';
import 'package:smartheritage/screens/auth/complete_phone_screen.dart';
import 'package:smartheritage/screens/auth/login_screen.dart';
import 'package:smartheritage/services/api_client.dart';
import 'package:smartheritage/services/google_auth.dart';
import 'package:smartheritage/services/token_store.dart';
import 'package:smartheritage/state/auth_state.dart';

const _challenge = '00000000-0000-4000-8000-000000000021';
const _nextChallenge = '00000000-0000-4000-8000-000000000022';

http.Response _json(Object value, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(value)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

class _GoogleAuth extends GoogleAuth {
  @override
  Future<String?> signIn() async => 'test-google-token';
}

Future<void> _openLogin(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push<bool>(
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            ),
            child: const Text('Mở đăng nhập'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Mở đăng nhập'));
  await tester.pumpAndSettle();
}

Future<void> _enterPassword(WidgetTester tester) async {
  await tester.enterText(
    find.byType(TextFormField).first,
    'visitor@example.com',
  );
  await tester.enterText(find.byType(TextFormField).at(1), 'sample-password');
  await tester.tap(find.text('Đăng nhập'));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester, String otp) async {
  await tester.enterText(
    find.byKey(const ValueKey('visitor-session-otp')),
    otp,
  );
  await tester.tap(find.text('Xác nhận chuyển'));
  await tester.pumpAndSettle();
}

void main() {
  late AuthController originalAuth;
  late FavoriteRepository originalFavorites;
  late GoogleAuth originalGoogle;
  late List<http.Request> attempts;
  late List<Map<String, dynamic>> transfers;
  late bool googleNeedsPhone;
  late int? transferErrorStatus;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TokenStore.instance.clear();
    originalAuth = AuthController.instance;
    originalFavorites = FavoriteRepository.instance;
    originalGoogle = GoogleAuth.instance;
    attempts = [];
    transfers = [];
    googleNeedsPhone = false;
    transferErrorStatus = null;
    GoogleAuth.instance = _GoogleAuth();
    final api = ApiClient(
      baseUrl: 'http://test.local/api/v1',
      httpClient: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/favorites')) return _json([]);
        if (path.endsWith('/auth/login') || path.endsWith('/auth/google')) {
          attempts.add(request);
          return _json({
            'message': 'An active visitor session already exists',
            'details': [
              {
                'code': 'VISITOR_SESSION_ACTIVE',
                'challengeId': attempts.length == 1
                    ? _challenge
                    : _nextChallenge,
              },
            ],
          }, 409);
        }
        if (path.endsWith('/auth/session/transfer')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          transfers.add(body);
          if (transferErrorStatus case final status?) {
            return _json({'message': 'Internal transfer rejection'}, status);
          }
          if (body['otp'] != '012345') {
            return _json({'message': 'Invalid or expired code'}, 400);
          }
          return _json({
            'accessToken': 'transferred-access',
            'refreshToken': 'transferred-refresh',
            'user': {
              'id': 'visitor',
              'email': 'visitor@example.com',
              if (googleNeedsPhone) 'googleUid': 'test-google-account',
            },
          });
        }
        return _json({}, 404);
      }),
    );
    FavoriteRepository.instance = FavoriteRepository(api: api);
    AuthController.instance = AuthController(api: api);
  });

  tearDown(() async {
    AuthController.instance = originalAuth;
    FavoriteRepository.instance = originalFavorites;
    GoogleAuth.instance = originalGoogle;
    await TokenStore.instance.clear();
  });

  testWidgets('transfer requires confirmation before replacing the session', (
    tester,
  ) async {
    await _openLogin(tester);
    await _enterPassword(tester);
    expect(find.text('Chuyển đăng nhập sang thiết bị này?'), findsOneWidget);
    expect(find.textContaining(_challenge), findsNothing);
    expect(TokenStore.instance.hasSession, isFalse);

    await _confirm(tester, '123');
    expect(find.text('Mã gồm 6 chữ số'), findsOneWidget);
    expect(transfers, isEmpty);

    await _confirm(tester, '012345');
    expect(transfers, [
      {'challengeId': _challenge, 'otp': '012345'},
    ]);
    expect(AuthController.instance.user?.id, 'visitor');
    expect(TokenStore.instance.refreshToken, 'transferred-refresh');
    expect(find.text('Mở đăng nhập'), findsOneWidget);
  });

  testWidgets('rejected code allows a new challenge and cancellation', (
    tester,
  ) async {
    await _openLogin(tester);
    await _enterPassword(tester);
    await _confirm(tester, '000000');
    expect(find.textContaining('hết hạn'), findsOneWidget);
    expect(AuthController.instance.isLoggedIn, isFalse);

    await tester.tap(find.text('Thử đăng nhập lại'));
    await tester.pumpAndSettle();
    expect(attempts, hasLength(2));
    final otp = tester.widget<TextFormField>(
      find.byKey(const ValueKey('visitor-session-otp')),
    );
    expect(otp.controller?.text, isEmpty);
    await tester.tap(find.text('Huỷ'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(transfers, [
      {'challengeId': _challenge, 'otp': '000000'},
    ]);
    expect(TokenStore.instance.hasSession, isFalse);
  });

  testWidgets('Google uses the same prompt and still requests a phone number', (
    tester,
  ) async {
    googleNeedsPhone = true;
    await _openLogin(tester);
    final google = find.widgetWithText(OutlinedButton, 'Tiếp tục với Google');
    await tester.ensureVisible(google);
    await tester.tap(google);
    await tester.pumpAndSettle();
    expect(attempts.single.url.path, endsWith('/auth/google'));
    expect(find.text('Chuyển đăng nhập sang thiết bị này?'), findsOneWidget);
    await _confirm(tester, '012345');
    expect(find.byType(CompletePhoneScreen), findsOneWidget);
    expect(TokenStore.instance.hasSession, isTrue);
  });

  testWidgets(
    'rate limit asks the visitor to wait and keeps the session empty',
    (tester) async {
      transferErrorStatus = 429;
      await _openLogin(tester);
      await _enterPassword(tester);
      await _confirm(tester, '012345');
      expect(
        find.text('Bạn đã thử quá nhiều lần. Vui lòng chờ rồi thử lại.'),
        findsOneWidget,
      );
      expect(find.text('Internal transfer rejection'), findsNothing);
      expect(TokenStore.instance.hasSession, isFalse);
    },
  );
}
