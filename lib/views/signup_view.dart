import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'models/app_user.dart';
import 'number_verification_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
class SignupView extends StatefulWidget {
  const SignupView({super.key});

  @override
  State<SignupView> createState() => _SignupViewState();
}

class _SignupViewState extends State<SignupView> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _countryController = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _obscurePassword = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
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
              color: Colors.white.withOpacity(0.7), // This warning can be ignored for now
            ),
          ),
          // Signup form content
          SafeArea(
        child: SingleChildScrollView(
          child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                    SizedBox(height: 32.h),
                    Text(
                  "Dont have an Account?",
                  style: TextStyle(
                        fontSize: 22.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                    SizedBox(height: 2.h),
                    Text(
                  "Sign Up",
                  style: TextStyle(
                        fontSize: 20.sp,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFE86B2A),
                  ),
                ),
                    SizedBox(height: 32.h),
                // Full Name
                TextField(
                  controller: _nameController,
                  cursorColor: Color(0xFFE86B2A),
                  decoration: InputDecoration(
                    hintText: 'Full Name',
                        contentPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                    border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                      borderSide: const BorderSide(color: Colors.black12),
                    ),
                    focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                      borderSide: const BorderSide(color: Color(0xFFE86B2A), width: 2),
                    ),
                  ),
                ),
                    SizedBox(height: 16.h),
                // Email Address
                TextField(
                  controller: _emailController,
                  cursorColor: Color(0xFFE86B2A),
                  decoration: InputDecoration(
                    hintText: 'Email Address',
                        contentPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                    border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                      borderSide: const BorderSide(color: Colors.black12),
                    ),
                    focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                      borderSide: const BorderSide(color: Color(0xFFE86B2A), width: 2),
                    ),
                  ),
                ),
                    SizedBox(height: 16.h),
                // Password
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  cursorColor: Color(0xFFE86B2A),
                  decoration: InputDecoration(
                    hintText: 'Password',
                        contentPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                    border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                      borderSide: const BorderSide(color: Colors.black12),
                    ),
                    focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                      borderSide: const BorderSide(color: Color(0xFFE86B2A), width: 2),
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
                    SizedBox(height: 16.h),
                // Country
                TextField(
                  controller: _countryController,
                  cursorColor: Color(0xFFE86B2A),
                  decoration: InputDecoration(
                    hintText: 'Country',
                        contentPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                    border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                      borderSide: const BorderSide(color: Colors.black12),
                    ),
                    focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24.r),
                      borderSide: const BorderSide(color: Color(0xFFE86B2A), width: 2),
                    ),
                  ),
                ),
                    SizedBox(height: 24.h),
                // Sign up button
                SizedBox(
                  width: double.infinity,
                      height: 52.h,
                  child: ElevatedButton(
                    onPressed: () async {
                      setState(() {
                        _loading = true;
                        _error = null;
                      });
                      try {
                        UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
                          email: _emailController.text.trim(),
                          password: _passwordController.text.trim(),
                        );
                        final user = userCredential.user;
                        if (user != null) {
                          final email = _emailController.text.trim();
                          final appUser = AppUser(
                            uid: user.uid,
                            fullName: _nameController.text.trim(),
                            email: email,
                            country: _countryController.text.trim(),
                            userType: email == 'admin@gmail.com' ? 'admin' : 'user',
                          );
                          print('User created:  {user.uid}');
                          print('AppUser map:  {appUser.toMap()}');
                          try {
                            await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
                              ...appUser.toMap(),
                              'otp_verified': false,
                              'createdAt': FieldValue.serverTimestamp(),
                            });
                            print('Firestore write successful!');
                          } catch (e) {
                            print('Firestore write failed: $e');
                          }
                        }
                        if (!mounted) return;
                        setState(() => _loading = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Account has successfully been created'),
                            backgroundColor: Colors.green,
                          ),
                        );
                        // Navigate to number verification, passing userId
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (context) => NumberVerificationView(userId: user!.uid)),
                        );
                      } on FirebaseAuthException catch (e) {
                        print('FirebaseAuthException: $e');
                        if (!mounted) return;
                        setState(() {
                          _loading = false;
                          _error = e.message;
                        });
                      } catch (e) {
                        print('General Exception: $e');
                        if (!mounted) return;
                        setState(() {
                          _loading = false;
                          _error = 'An error occurred. Please try again.';
                        });
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE86B2A),
                      shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28.r),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Sign up',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                ),
                if (_loading)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 12.h),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_error != null)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    child: Center(
                      child: Text(_error!, style: TextStyle(color: Colors.red, fontSize: 14.sp)),
                  ),
                ),
                    SizedBox(height: 16.h),
                // Login button
                SizedBox(
                  width: double.infinity,
                      height: 52.h,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Color(0xFF23A6B7)),
                      backgroundColor: const Color(0xFFEAF6F8),
                      shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28.r),
                      ),
                    ),
                    child: const Text(
                      'Login',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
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
                        Text("Already have an account? ", style: TextStyle(color: Colors.black54)),
                    GestureDetector(
                      onTap: () {},
                          child: Text(
                        'Login.',
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                    SizedBox(height: 24.h),
                // Align(
                //   alignment: Alignment.bottomCenter,
                //   child: Padding(
                //     padding: EdgeInsets.only(bottom: 16),
                //     child: Container(
                //       width: 120,
                //       height: 4,
                //       decoration: BoxDecoration(
                //         color: Colors.black,
                //         borderRadius: BorderRadius.circular(2),
                //       ),
                //     ),
                //   ),
                // ),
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
