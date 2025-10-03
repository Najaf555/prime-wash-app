import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'views/splash_screen.dart';
import 'views/login_view.dart';
import 'views/onboarding.dart';
import 'utils/credential_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  
  // Clear any existing authentication state on app restart
  await _clearAuthState();
  
  runApp(const MyApp());
}

// Function to clear authentication state on app restart
Future<void> _clearAuthState() async {
  try {
    // Sign out from Firebase Auth
    await FirebaseAuth.instance.signOut();
    
    // Clear user session but preserve Remember Me credentials
    // This allows users to return to login with saved credentials
    await CredentialManager.clearUserSession();
    
    print('Authentication state cleared on app restart, Remember Me credentials preserved');
  } catch (e) {
    print('Error clearing auth state: $e');
  }
}



class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return MaterialApp(
          title: 'Prime Wash',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            primarySwatch: Colors.blue,
            visualDensity: VisualDensity.adaptivePlatformDensity,
          ),
          home: const AuthGate(),
        );
      },
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    // Show splash screen for a brief moment
    await Future.delayed(const Duration(milliseconds: 1000));
    
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SplashScreen();
    }
    
    // Always show onboarding screen on app restart
    return OnboardingScreen(
      onComplete: () {
        // Navigate to login when onboarding is completed
        // This will be handled by the onboarding screen itself
      },
    );
  }
}
