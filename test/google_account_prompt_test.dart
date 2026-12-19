import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:smartheritage/screens/auth/login_screen.dart';
import 'package:smartheritage/services/google_auth.dart';
import 'package:smartheritage/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoCredentialPlatform extends GoogleSignInPlatform {
  @override
  Future<void> init(InitParameters params) async {}

  @override
  Stream<AuthenticationEvent>? get authenticationEvents => null;

  @override
  Future<AuthenticationResults> authenticate(AuthenticateParameters params) async {
    throw const GoogleSignInException(
      code: GoogleSignInExceptionCode.unknownError,
      description: 'No credential available: No credentials available',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('TC_AUTH_09: Android account prompt works before Firebase initializes', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final original = GoogleSignInPlatform.instance;
    final auth = GoogleAuth.instance;
    GoogleSignInPlatform.instance = _NoCredentialPlatform();
    GoogleAuth.instance = GoogleAuth();
    addTearDown(() {
      GoogleAuth.instance = auth;
      GoogleSignInPlatform.instance = original;
    });
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('smartheritage/system'), (call) async {
        calls.add(call.method);
        return true;
      },
    );
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const LoginScreen()));
    final button = find.widgetWithText(OutlinedButton, 'Tiếp tục với Google');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Thêm tài khoản Google'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(calls, isEmpty);
    await tester.tap(find.byKey(const ValueKey('add-google-account')));
    await tester.pumpAndSettle();
    expect(calls, ['openAddGoogleAccount']);
  });
}

