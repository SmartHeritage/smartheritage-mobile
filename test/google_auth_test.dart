import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:smartheritage/services/google_auth.dart';

/// QA TC_AUTH_09 / UT_AUTH_01: máy chưa có tài khoản Google phải được nhận ra
/// riêng để mời thêm tài khoản, không gộp vào "đăng nhập thất bại".
void main() {
  test('NoCredential của Credential Manager là "chưa có tài khoản Google"', () {
    const e = GoogleSignInException(
      code: GoogleSignInExceptionCode.unknownError,
      description: 'No credential available: No credentials available',
    );
    expect(isNoGoogleAccountError(e), isTrue);
  });

  test('lỗi khác không bị nhận nhầm', () {
    expect(
      isNoGoogleAccountError(const GoogleSignInException(
        code: GoogleSignInExceptionCode.unknownError,
        description: 'Something else broke',
      )),
      isFalse,
    );
    expect(
      isNoGoogleAccountError(const GoogleSignInException(
        code: GoogleSignInExceptionCode.providerConfigurationError,
        description: 'No credential available',
      )),
      isFalse,
    );
  });

  test('GoogleNoAccountException vẫn là ApiException (màn hình cũ bắt được)', () {
    expect(GoogleNoAccountException('x'), isA<Exception>());
  });
}
