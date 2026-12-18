import 'package:easy_auth/src/apple_login_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iOS defaults to native and macOS requires provisioning opt-in', () {
    expect(shouldUseNativeAppleLogin(TargetPlatform.iOS), isTrue);
    expect(shouldUseNativeAppleLogin(TargetPlatform.macOS), isFalse);
    expect(
      shouldUseNativeAppleLogin(TargetPlatform.macOS, macOSNativeEnabled: true),
      isTrue,
    );
    expect(
      shouldUseNativeAppleLogin(
        TargetPlatform.android,
        macOSNativeEnabled: true,
      ),
      isFalse,
    );
    expect(shouldUseNativeAppleLogin(TargetPlatform.android), isFalse);
    expect(shouldUseNativeAppleLogin(TargetPlatform.windows), isFalse);
    expect(shouldUseNativeAppleLogin(TargetPlatform.linux), isFalse);
  });
}
