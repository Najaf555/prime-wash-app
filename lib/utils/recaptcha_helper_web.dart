import 'package:firebase_auth/firebase_auth.dart';

class RecaptchaHelperInterface {
  RecaptchaVerifier? _recaptchaVerifier;
  bool _recaptchaRegistered = false;

  bool get isWeb => true;

  void initializeRecaptcha() {
    // For now, we'll initialize reCAPTCHA when needed
    _recaptchaRegistered = true;
  }

  RecaptchaVerifier? getRecaptchaVerifier() {
    // Return null to force using our custom reCAPTCHA instead of Firebase's redirecting one
    return null;
    
    // Original code (commented out to prevent redirects):
    /*
    if (_recaptchaVerifier == null) {
      try {
        // Create a new RecaptchaVerifier instance
        _recaptchaVerifier = RecaptchaVerifier(
          auth: FirebaseAuthPlatform.instance,
          container: 'recaptcha',
          size: RecaptchaVerifierSize.normal,
          theme: RecaptchaVerifierTheme.light,
          onSuccess: () {
            print('reCAPTCHA Completed!');
          },
          onError: (FirebaseAuthException error) {
            print('reCAPTCHA Error: ${error.message}');
          },
          onExpired: () {
            print('reCAPTCHA Expired!');
          },
        );
      } catch (e) {
        print('Error creating RecaptchaVerifier: $e');
        return null;
      }
    }
    return _recaptchaVerifier;
    */
  }

  void clearRecaptcha() {
    _recaptchaVerifier?.clear();
    _recaptchaVerifier = null;
  }
} 