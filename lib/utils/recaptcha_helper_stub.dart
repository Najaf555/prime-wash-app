class RecaptchaHelperInterface {
  bool get isWeb => false;

  void initializeRecaptcha() {
    // No-op for non-web platforms
  }

  dynamic getRecaptchaVerifier() {
    return null;
  }

  void clearRecaptcha() {
    // No-op for non-web platforms
  }
} 