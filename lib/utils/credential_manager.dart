import 'package:shared_preferences/shared_preferences.dart';

/// Utility class for managing saved credentials across the app
class CredentialManager {
  /// Clear all saved credentials (called when manually clearing Remember Me)
  static Future<void> clearSavedCredentials() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove('rememberMe');
      await prefs.remove('savedEmail');
      await prefs.remove('savedPassword');
      print('🗑️ All saved credentials cleared manually');
    } catch (e) {
      print('Error clearing saved credentials: $e');
    }
  }

  /// Clear only user session data, keep Remember Me credentials (called when logging out)
  static Future<void> clearUserSession() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      // Keep Remember Me credentials
      // await prefs.remove('rememberMe');        // Keep this
      // await prefs.remove('savedEmail');       // Keep this  
      // await prefs.remove('savedPassword');    // Keep this
      
      // Only clear user session data
      await prefs.remove('userType');
      await prefs.remove('userId');
      await prefs.remove('otp_verified');
      await prefs.remove('admin_password');
      
      print('✅ User session cleared, Remember Me credentials preserved');
    } catch (e) {
      print('Error clearing user session: $e');
    }
  }

  /// Clear everything including Remember Me credentials (called when user wants to completely reset)
  static Future<void> clearEverything() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.clear(); // This clears everything
      print('🗑️ All app data cleared including Remember Me credentials');
    } catch (e) {
      print('Error clearing all data: $e');
    }
  }

  /// Save credentials to SharedPreferences
  static Future<void> saveCredentials({
    required String email,
    required String password,
  }) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool('rememberMe', true);
      await prefs.setString('savedEmail', email);
      await prefs.setString('savedPassword', password);
      print('✅ Credentials saved for Remember Me');
    } catch (e) {
      print('Error saving credentials: $e');
    }
  }

  /// Load saved credentials from SharedPreferences
  static Future<Map<String, dynamic>?> loadSavedCredentials() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      bool wasRememberMeEnabled = prefs.getBool('rememberMe') ?? false;
      
      if (wasRememberMeEnabled) {
        String? savedEmail = prefs.getString('savedEmail');
        String? savedPassword = prefs.getString('savedPassword');
        
        if (savedEmail != null && savedPassword != null) {
          return {
            'email': savedEmail,
            'password': savedPassword,
            'rememberMe': true,
          };
        }
      }
      return null;
    } catch (e) {
      print('Error loading saved credentials: $e');
      return null;
    }
  }

  /// Clear saved credentials
  static Future<void> clearCredentials() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove('rememberMe');
      await prefs.remove('savedEmail');
      await prefs.remove('savedPassword');
      print('🗑️ Saved credentials cleared');
    } catch (e) {
      print('Error clearing saved credentials: $e');
    }
  }
}
