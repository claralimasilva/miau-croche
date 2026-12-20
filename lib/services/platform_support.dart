import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

@visibleForTesting
bool? debugAndroidServicesOverride;

/// Android-only integrations are unavailable even if a browser runs on Android.
bool get supportsAndroidServices =>
    !kIsWeb && (debugAndroidServicesOverride ?? Platform.isAndroid);
