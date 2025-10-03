import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'signup_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_view.dart';
import 'admin_dashboard_view.dart';
import 'cleaner_dashboard_view.dart';
import '../utils/credential_manager.dart';

/// LoginView - Always shown first on app restart
/// This screen handles user authentication and navigation based on user type
/// Users must log in every time they open the app (no persistent login)
class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  bool rememberMe = false;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Load saved credentials if "Remember Me" was previously enabled
  Future<void> _loadSavedCredentials() async {
    try {
      final savedData = await CredentialManager.loadSavedCredentials();
      
      if (savedData != null) {
        setState(() {
          rememberMe = true;
          _emailController.text = savedData['email'];
          _passwordController.text = savedData['password'];
        });
        print('✅ Saved credentials loaded: ${savedData['email']}');
      }
    } catch (e) {
      print('Error loading saved credentials: $e');
    }
  }

  /// Save credentials to SharedPreferences if "Remember Me" is enabled
  Future<void> _saveCredentials() async {
    try {
      if (rememberMe) {
        await CredentialManager.saveCredentials(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      } else {
        // Clear saved credentials if Remember Me is unchecked
        await CredentialManager.clearCredentials();
      }
    } catch (e) {
      print('Error saving credentials: $e');
    }
  }



  // Function to get user type from Firestore and navigate accordingly
  Future<void> _navigateBasedOnUserType(String userId) async {
    try {
      // Get user document from Firestore
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      print(userDoc.id);
      if (userDoc.exists) {
        // Safely get fields with proper error handling
        String userType = 'user';
        bool otpVerified = false;
        String phoneNumber = '';
        String createdBy = '';
        
        try {
          userType = userDoc.get('userType') ?? 'user';
        } catch (e) {
          print('Error getting userType: $e');
          userType = 'user';
        }
        
        try {
          otpVerified = userDoc.get('otp_verified') ?? false;
        } catch (e) {
          print('Error getting otp_verified: $e');
          otpVerified = false;
        }
        
        try {
          phoneNumber = userDoc.get('phone_number') ?? '';
        } catch (e) {
          print('Error getting phone_number: $e');
          phoneNumber = '';
        }
        
        try {
          createdBy = userDoc.get('createdBy') ?? '';
        } catch (e) {
          print('Error getting createdBy: $e');
          createdBy = '';
        }

        print("user type is: $userType");
        print("created by: $createdBy");
        
        // Save user type and OTP status to SharedPreferences
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString('userType', userType);
        await prefs.setString('userId', userId);
        await prefs.setBool('otp_verified', otpVerified);
        
        // Navigate based on user type only, regardless of OTP verification status
        // Users can handle phone verification later from their profile if needed
        switch (userType.toLowerCase()) {
          case 'admin':
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const AdminDashboardView(selectedIndex: 0)),
            );
            break;
          case 'cleaner':
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const CleanerDashboardView(selectedIndex: 0)),
            );
            break;
          case 'user':
          default:
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const HomeView(isAdmin: false)),
            );
            break;
        }
      } else {
        // User document doesn't exist, create a default user document
        await FirebaseFirestore.instance.collection('users').doc(userId).set({
          'userType': 'user',
          'otp_verified': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
        
        // Navigate to home view for new users
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomeView(isAdmin: false)),
        );
      }
    } catch (e) {
      print('Error navigating based on user type: $e');
      // Fallback navigation to home view
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomeView(isAdmin: false)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // Background image (no blur)
          Positioned.fill(
            child: Image.asset(
              'assets/images/background_image.png',
              fit: BoxFit.cover,
            ),
          ),
          // Semi-transparent white overlay
          Positioned.fill(
            child: Container(
              color: Colors.white.withOpacity(0.7),
            ),
          ),
          // Login form content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 32.h),
                    Text(
                      'Welcome Back',
                      style: TextStyle(
                        fontSize: 24.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          'Ready to Get Your ',
                          style: TextStyle(
                            fontSize: 20.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          'Car Cleaned?',
                          style: TextStyle(
                            fontSize: 20.sp,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF23A6B7),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 32.h),
                    // Email field
                    TextField(
                      controller: _emailController,
                      cursorColor: Color(0xFF23A6B7),
                      decoration: InputDecoration(
                        hintText: 'Email',
                        contentPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                          borderSide: BorderSide(color: Colors.black12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                          borderSide: BorderSide(color: Color(0xFF23A6B7), width: 2.w),
                        ),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    // Password field
                    TextField(
                      controller: _passwordController,
                      cursorColor: Color(0xFF23A6B7),
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        hintText: 'Password',
                        contentPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                          borderSide: BorderSide(color: Colors.black12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                          borderSide: BorderSide(color: Color(0xFF23A6B7), width: 2.w),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            color: Colors.black38,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Checkbox(
                          value: rememberMe,
                          activeColor: Color(0xFF23A6B7),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4.r)),
                          onChanged: (val) async {
                            setState(() {
                              rememberMe = val ?? false;
                            });
                            
                            // Save or clear credentials based on checkbox state
                            if (val == true && _emailController.text.isNotEmpty && _passwordController.text.isNotEmpty) {
                              // Save credentials immediately when checking the box
                              await _saveCredentials();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Credentials will be remembered'),
                                    backgroundColor: Color(0xFF23A6B7),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            } else if (val == false) {
                              // Clear saved credentials when unchecking
                              await _saveCredentials();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Credentials will not be saved'),
                                    backgroundColor: Colors.orange,
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                        Text(
                          'Remember Me',
                          style: TextStyle(fontSize: 13.sp),
                        ),
                        Spacer(),
                        TextButton(
                          onPressed: () {},
                          child: Text(
                            'Forgot Password',
                            style: TextStyle(color: Colors.black54, fontSize: 13.sp),
                          ),
                        ),
                      ],
                    ),
                    // Show indicator when credentials are loaded
                    if (rememberMe && _emailController.text.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(left: 32.w, top: 4.h),
                        child: Row(
                          children: [
                            Text(
                              'Credentials will be saved',
                              style: TextStyle(
                                color: Color(0xFF23A6B7),
                                fontSize: 11.sp,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            Spacer(),
                            TextButton(
                              onPressed: () async {
                                await CredentialManager.clearSavedCredentials();
                                setState(() {
                                  rememberMe = false;
                                  _emailController.clear();
                                  _passwordController.clear();
                                });
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Saved credentials cleared'),
                                      backgroundColor: Colors.orange,
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                }
                              },
                              child: Text(
                                'Clear',
                                style: TextStyle(
                                  color: Colors.orange,
                                  fontSize: 10.sp,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    SizedBox(height: 16.h),
                    // Login button
                    SizedBox(
                      width: double.infinity,
                      height: 48.h,
                      child: ElevatedButton(
                        onPressed: () async {
                          setState(() {
                            _loading = true;
                            _error = null;
                          });
                          try {
                            // Sign in with Firebase Auth
                            UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
                              email: _emailController.text.trim(),
                              password: _passwordController.text.trim(),
                            );
                            
                            // Save credentials if "Remember Me" is checked
                            await _saveCredentials();
                            
                            // Store admin password if user is admin
                            if (_emailController.text.trim() == 'admin@gmail.com') {
                              SharedPreferences prefs = await SharedPreferences.getInstance();
                              await prefs.setString('admin_password', _passwordController.text.trim());
                            }
                            
                            setState(() => _loading = false);
                            
                            // Navigate based on user type from Firestore
                            await _navigateBasedOnUserType(userCredential.user!.uid);
                            
                          } on FirebaseAuthException catch (e) {
                            setState(() {
                              _loading = false;
                              _error = e.message;
                            });
                          } catch (e) {
                            setState(() {
                              _loading = false;
                              _error = 'An error occurred. Please try again.';
                            });
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Color(0xFF23A6B7),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28.r),
                          ),
                          elevation: 0,
                        ),
                        child: _loading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : Text(
                                'Login',
                                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 8.h),
                        child: Center(
                          child: Text(_error!, style: TextStyle(color: Colors.red, fontSize: 14.sp)),
                        ),
                      ),
                    SizedBox(height: 16.h),
                    // Sign up button
                    SizedBox(
                      width: double.infinity,
                      height: 48.h,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => SignupView()),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Color(0xFFE86B2A)),
                          backgroundColor: Color(0xFFFDE8DF),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28.r),
                          ),
                        ),
                        child: Text(
                          'Sign up',
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFE86B2A),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 24.h),
                    Row(
                      children: [
                        Expanded(child: Divider(thickness: 1.h)),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8.w),
                          child: Text('Or', style: TextStyle(color: Colors.black54)),
                        ),
                        Expanded(child: Divider(thickness: 1.h)),
                      ],
                    ),
                    SizedBox(height: 16.h),
                    // Social login buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _socialIcon('assets/images/google.png'),
                        SizedBox(width: 16.w),
                        _socialIcon('assets/images/facebook.png'),
                        SizedBox(width: 16.w),
                        _socialIcon('assets/images/instagram.png'),
                      ],
                    ),
                    SizedBox(height: 24.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text("Don't have an account? ", style: TextStyle(color: Colors.black54)),
                        GestureDetector(
                          onTap: () {},
                          child: Text(
                            'Sign Up.',
                            style: TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _socialIcon(String assetPath) {
    return Container(
      width: 44.w,
      height: 44.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 4.r,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Image.asset(assetPath, width: 24.w, height: 24.w),
      ),
    );
  }
}
