import 'package:flutter/foundation.dart';

/// macOS native authorization requires an appropriately provisioned build.
bool shouldUseNativeAppleLogin(
  TargetPlatform platform, {
  bool macOSNativeEnabled = false,
}) {
  return platform == TargetPlatform.iOS ||
      (platform == TargetPlatform.macOS && macOSNativeEnabled);
}
