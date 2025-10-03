// This file uses conditional imports to provide reCAPTCHA functionality
// On web: imports recaptcha_helper_web.dart
// On other platforms: imports recaptcha_helper_stub.dart

import 'recaptcha_helper_web.dart' if (dart.library.io) 'recaptcha_helper_stub.dart';
 
class RecaptchaHelper {
  static final RecaptchaHelperInterface _instance = RecaptchaHelperInterface();
  static RecaptchaHelperInterface get instance => _instance;
} 