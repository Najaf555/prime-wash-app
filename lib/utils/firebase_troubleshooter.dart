import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FirebaseTroubleshooter {
  static Future<void> clearFirebaseCache() async {
    try {
      // Sign out current user
      await FirebaseAuth.instance.signOut();
      
      // Clear SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      
      print('Firebase cache cleared successfully');
    } catch (e) {
      print('Error clearing Firebase cache: $e');
    }
  }

  static Future<bool> checkAppVerification() async {
    try {
      final appCheck = FirebaseAppCheck.instance;
      final token = await appCheck.getToken();
      return token != null;
    } catch (e) {
      print('App verification check failed: $e');
      return false;
    }
  }

  static Future<void> reinitializeAppCheck() async {
    try {
      // Try to reinitialize App Check
      await FirebaseAppCheck.instance.activate(
        androidProvider: AndroidProvider.debug,
        appleProvider: AppleProvider.debug,
      );
      print('App Check reinitialized successfully');
    } catch (e) {
      print('Failed to reinitialize App Check: $e');
    }
  }

  static String getTroubleshootingSteps() {
    return '''
Troubleshooting Steps:
1. Clear app data and cache
2. Uninstall and reinstall the app
3. Check internet connection
4. Try using a different phone number
5. Wait 5-10 minutes before retrying
6. Ensure Google Play Services is up to date
7. Check if the device has Google Play Store installed
    ''';
  }
} 