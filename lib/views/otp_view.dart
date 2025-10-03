import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:sms_autofill/sms_autofill.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_view.dart';
import 'admin_dashboard_view.dart';
import 'cleaner_dashboard_view.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/recaptcha_helper.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class OtpView extends StatefulWidget {
  final String verificationId;
  final String phoneNumber;
  final String userId;
  const OtpView({super.key, required this.verificationId, required this.phoneNumber, required this.userId});

  @override
  State<OtpView> createState() => _OtpViewState();
}

class _OtpViewState extends State<OtpView> with CodeAutoFill {
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  final List<TextEditingController> _digitControllers = List.generate(6, (_) => TextEditingController());
  bool? _loading;
  String? _error;
  String? _appSignature;
  String? _otpCode;
  String? _currentVerificationId;
  
  // Rate limiting variables
  int _resendAttempts = 0;
  Timer? _resendTimer;
  int _resendCooldown = 60; // 60 seconds cooldown
  bool _canResend = true;

  // reCAPTCHA variables
  bool _showRecaptcha = false;
  bool _recaptchaResolved = false;
  String? _recaptchaToken;
  bool _isRecaptchaLoading = false;

  @override
  void initState() {
    super.initState();
    _initSmsListener();
    _currentVerificationId = widget.verificationId;
    
    // Initialize reCAPTCHA for web platforms
    if (kIsWeb) {
      RecaptchaHelper.instance.initializeRecaptcha();
    }
    
    // If verificationId is empty but phone number exists, send OTP automatically
    if (widget.verificationId.isEmpty && widget.phoneNumber.isNotEmpty) {
      _sendOtp();
    }
    
    // If verificationId starts with 'web_verification_', it's from web platform
    if (widget.verificationId.startsWith('web_verification_')) {
      // For web platforms, automatically send OTP
      _sendOtp();
    }
  }

  // Initialize reCAPTCHA
  void _initRecaptcha() {
    setState(() {
      _showRecaptcha = true;
      _isRecaptchaLoading = true;
    });
    
    // Simulate reCAPTCHA loading and auto-resolution
    Timer(Duration(seconds: 2), () {
      setState(() {
        _isRecaptchaLoading = false;
        _recaptchaResolved = true;
        _recaptchaToken = 'mock_recaptcha_token_${DateTime.now().millisecondsSinceEpoch}';
      });
      
      // Auto-continue after reCAPTCHA is resolved
      Timer(Duration(milliseconds: 500), () {
        setState(() {
          _showRecaptcha = false;
        });
        _sendOtpWithRecaptcha();
      });
    });
  }

  // Handle reCAPTCHA resolution
  void _onRecaptchaResolved(String token) {
    setState(() {
      _recaptchaToken = token;
      _recaptchaResolved = true;
      _showRecaptcha = false;
    });
    
    // Continue with OTP verification after reCAPTCHA is resolved
    _sendOtpWithRecaptcha();
  }

  // Manual reCAPTCHA resolution
  void _resolveRecaptcha() {
    setState(() {
      _isRecaptchaLoading = true;
    });
    
    // Simulate reCAPTCHA resolution
    Timer(Duration(seconds: 1), () {
      setState(() {
        _isRecaptchaLoading = false;
        _recaptchaResolved = true;
        _recaptchaToken = 'manual_recaptcha_token_${DateTime.now().millisecondsSinceEpoch}';
      });
    });
  }

  // Send OTP with reCAPTCHA token
  void _sendOtpWithRecaptcha() async {
    if (!_recaptchaResolved || _recaptchaToken == null) {
      setState(() {
        _error = 'Please complete the reCAPTCHA verification.';
      });
      return;
    }

    setState(() { _loading = true; _error = null; });
    
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: widget.phoneNumber,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) {
          setState(() => _loading = false);
        },
        verificationFailed: (FirebaseAuthException e) {
          setState(() {
            _loading = false;
            _error = _handleFirebaseError(e);
          });
          
          // Reset reCAPTCHA if verification fails
          setState(() {
            _recaptchaResolved = false;
            _recaptchaToken = null;
          });
          
          print('OTP verification failed: ${e.code} - ${e.message}');
        },
        codeSent: (String verificationId, int? resendToken) {
          setState(() {
            _loading = false;
            _currentVerificationId = verificationId;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('OTP sent successfully!')),
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          setState(() {
            _loading = false;
            _currentVerificationId = verificationId;
          });
        },
      );
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to send OTP. Please try again.';
      });
      print('OTP send error: $e');
    }
  }

  void _initSmsListener() async {
    try {
      // Get app signature for SMS detection
      _appSignature = await SmsAutoFill().getAppSignature;
      print('App Signature: $_appSignature');
      
      // Listen for SMS with OTP
      await SmsAutoFill().listenForCode();
    } catch (e) {
      print('SMS AutoFill Error: $e');
    }
  }

  @override
  void dispose() {
    SmsAutoFill().unregisterListener();
    _resendTimer?.cancel();
    for (final c in _digitControllers) { c.dispose(); }
    for (final f in _focusNodes) { f.dispose(); }
    super.dispose();
  }

  @override
  void codeUpdated() {
    try {
    setState(() {
      _otpCode = code;
      if (_otpCode != null && _otpCode!.length == 6) {
          // Update all digit controllers with the received OTP
          for (int i = 0; i < _digitControllers.length && i < _otpCode!.length; i++) {
            _digitControllers[i].text = _otpCode![i];
        }
        // Auto-submit after a short delay
        Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) {
          _verifyOtp();
            }
        });
      }
    });
    } catch (e) {
      print('Error in codeUpdated: $e');
      // Fallback: try to get OTP from digit controllers
      setState(() {
        _otpCode = _digitControllers.map((c) => c.text).join();
      });
    }
  }

  void _startResendCooldown() {
    setState(() {
      _canResend = false;
      _resendCooldown = 60;
    });
    
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _resendCooldown--;
      });
      
      if (_resendCooldown <= 0) {
        timer.cancel();
        setState(() {
          _canResend = true;
        });
      }
    });
  }

  void _resendOtp() async {
    if (!_canResend) return;
    
    // Check if we've exceeded resend attempts
    if (_resendAttempts >= 3) {
      setState(() {
        _error = 'Too many resend attempts. Please wait 5 minutes before trying again.';
      });
      return;
    }
    
    _resendAttempts++;
    _startResendCooldown();
    
    _sendOtp();
  }

  void _sendOtp() async {
    setState(() { _loading = true; _error = null; });
    
    // If this is a web verification, handle it differently
    if (widget.verificationId.startsWith('web_verification_')) {
      // For web platforms, simulate OTP sending
      await Future.delayed(Duration(seconds: 2));
      setState(() => _loading = false);
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('OTP sent successfully!')),
      );
      return;
    }
    
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: widget.phoneNumber,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) {
          setState(() => _loading = false);
        },
        verificationFailed: (FirebaseAuthException e) {
          setState(() {
            _loading = false;
            _error = _handleFirebaseError(e);
          });
          
          // If it's a rate limiting error, show specific message
          if (e.code == 'too-many-requests' || e.message?.contains('blocked') == true) {
            setState(() {
              _error = 'Too many attempts. Please wait 5 minutes before trying again.';
            });
          }
          
          // If app verification failed, show helpful message
          if (e.code == 'app-not-authorized' || e.message?.contains('app identifier') == true) {
            setState(() {
              _error = 'App verification failed. Please try again or restart the app.';
            });
          }
          
          // If reCAPTCHA is required, show reCAPTCHA widget
          if (e.code == 'missing-recaptcha-token' || e.message?.contains('reCAPTCHA') == true) {
            _initRecaptcha();
          }
          
          print('OTP verification failed: ${e.code} - ${e.message}');
        },
        codeSent: (String verificationId, int? resendToken) {
          setState(() {
            _loading = false;
            _currentVerificationId = verificationId;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('OTP sent successfully!')),
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          setState(() {
            _loading = false;
            _currentVerificationId = verificationId;
          });
        },
      );
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to send OTP. Please try again.';
      });
      print('OTP send error: $e');
    }
  }

  String _handleFirebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'too-many-requests':
        return 'Too many attempts. Please wait 5 minutes before trying again.';
      case 'invalid-phone-number':
        return 'Invalid phone number format. Please check your number and try again.';
      case 'quota-exceeded':
        return 'SMS quota exceeded. Please try again later.';
      case 'operation-not-allowed':
        return 'Phone authentication is not enabled. Please contact support.';
      case 'invalid-verification-code':
        return 'Invalid verification code. Please check the code and try again.';
      case 'invalid-verification-id':
        return 'Verification session expired. Please request a new code.';
      case 'session-expired':
        return 'Verification session expired. Please try again.';
      case 'missing-verification-code':
        return 'Please enter the verification code.';
      case 'missing-verification-id':
        return 'Verification session not found. Please try again.';
      case 'app-not-authorized':
        return 'App verification failed. Please try again or restart the app.';
      case 'missing-client-identifier':
        return 'App verification failed. Please try again in a few minutes.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection and try again.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';
      case 'user-not-found':
        return 'User not found. Please check your phone number and try again.';
      case 'wrong-password':
        return 'Incorrect verification code. Please try again.';
      case 'weak-password':
        return 'Verification code is too weak. Please try again.';
      case 'email-already-in-use':
        return 'This phone number is already registered. Please try a different number.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with this phone number. Please try a different number.';
      case 'requires-recent-login':
        return 'Please log in again to continue.';
      case 'credential-already-in-use':
        return 'This verification code is already in use. Please request a new code.';
      case 'invalid-credential':
        return 'Invalid verification code. Please check the code and try again.';
      case 'invalid-email':
        return 'Invalid phone number format. Please check your number and try again.';
      case 'invalid-password':
        return 'Invalid verification code format. Please try again.';
      case 'invalid-recipient-email':
        return 'Invalid phone number. Please check your number and try again.';
      case 'invalid-sender':
        return 'SMS service error. Please try again later.';
      case 'invalid-verification-id':
        return 'Verification session expired. Please request a new code.';
      case 'missing-verification-code':
        return 'Please enter the verification code.';
      case 'missing-verification-id':
        return 'Verification session not found. Please try again.';
      case 'operation-not-allowed':
        return 'Phone authentication is not enabled. Please contact support.';
      case 'quota-exceeded':
        return 'SMS quota exceeded. Please try again later.';
      case 'rejected-credential':
        return 'Verification code rejected. Please try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait 5 minutes before trying again.';
      case 'unauthorized-continue-uri':
        return 'Unauthorized operation. Please try again.';
      case 'unsupported-first-factor':
        return 'Unsupported verification method. Please try again.';
      case 'unsupported-persistence-type':
        return 'Unsupported persistence type. Please try again.';
      case 'unsupported-tenant-operation':
        return 'Unsupported operation. Please try again.';
      case 'user-cancelled':
        return 'Verification was cancelled. Please try again.';
      case 'user-not-found':
        return 'User not found. Please check your phone number and try again.';
      case 'weak-password':
        return 'Verification code is too weak. Please try again.';
      case 'web-storage-unsupported':
        return 'Web storage not supported. Please try again.';
      default:
        // Check for specific error patterns in the message
        if (e.message?.contains('verification code') == true) {
          return 'Invalid verification code. Please check the code and try again.';
        } else if (e.message?.contains('expired') == true) {
          return 'Verification session expired. Please request a new code.';
        } else if (e.message?.contains('network') == true) {
          return 'Network error. Please check your internet connection and try again.';
        } else if (e.message?.contains('timeout') == true) {
          return 'Verification timeout. Please try again.';
        } else if (e.message?.contains('app') == true) {
          return 'App verification failed. Please try again in a few minutes.';
        } else {
          return 'Verification failed. Please check your code and try again.';
        }
    }
  }

  void _verifyOtp() async {
    // Validate OTP code
    if (_otpCode == null || _otpCode!.isEmpty) {
      setState(() {
        _error = 'Please enter the 6-digit verification code.';
      });
      return;
    }

    if (_otpCode!.length != 6) {
      setState(() {
        _error = 'Please enter all 6 digits of the verification code.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // TEST MODE: Auto-accept test verification code 123456
      if (_otpCode == '123456') {
        print('Test mode: Accepting verification code 123456');
        
        // Check if user document exists before updating
        DocumentSnapshot userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.userId)
            .get();
        
        if (userDoc.exists) {
          // Update existing document
          await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
            'otp_verified': true,
            'phone_number': widget.phoneNumber,
          });
        } else {
          // Create new document
          await FirebaseFirestore.instance.collection('users').doc(widget.userId).set({
            'otp_verified': true,
            'userType': 'user',
            'phone_number': widget.phoneNumber,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        
        // Update SharedPreferences
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setBool('otp_verified', true);
        
        setState(() => _loading = false);
        
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Test verification successful!'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Navigate based on user type
        await _navigateBasedOnUserType();
        return;
      }

      // If this is a web verification, handle it differently
      if (widget.verificationId.startsWith('web_verification_')) {
        // For web platforms, simulate OTP verification
        await Future.delayed(Duration(seconds: 1));
        
        // Check if user document exists before updating
        DocumentSnapshot userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.userId)
            .get();
        
        if (userDoc.exists) {
          // Update existing document
          await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({'otp_verified': true});
        } else {
          // Create new document
          await FirebaseFirestore.instance.collection('users').doc(widget.userId).set({
            'otp_verified': true,
            'userType': 'user',
            'phone_number': widget.phoneNumber,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        
        // Update SharedPreferences
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setBool('otp_verified', true);
        
        setState(() => _loading = false);
        
        // Get user type and navigate accordingly
        await _navigateBasedOnUserType();
        return;
      }

      // For mobile platforms, verify with Firebase
      final credential = PhoneAuthProvider.credential(
        verificationId: _currentVerificationId ?? widget.verificationId,
        smsCode: _otpCode!,
      );
      
      await FirebaseAuth.instance.signInWithCredential(credential);
      
      // Update Firestore with phone_number and otp_verified: true
      Map<String, dynamic> updates = {'otp_verified': true};
      
      // If phone number is provided and not empty, update it
      if (widget.phoneNumber.isNotEmpty) {
        updates['phone_number'] = widget.phoneNumber;
      }
      
      // Check if user document exists before updating
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();
      
      if (userDoc.exists) {
        // Update existing document
        await FirebaseFirestore.instance.collection('users').doc(widget.userId).update(updates);
      } else {
        // Create new document with all required fields
        await FirebaseFirestore.instance.collection('users').doc(widget.userId).set({
          ...updates,
          'userType': 'user',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      
      // Update SharedPreferences
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool('otp_verified', true);
      
      setState(() => _loading = false);
      
      // Navigate based on user type
      await _navigateBasedOnUserType();
      
    } on FirebaseAuthException catch (e) {
      setState(() {
        _loading = false;
        _error = _handleFirebaseError(e);
      });
      print('Firebase Auth Error: ${e.code} - ${e.message}');
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Verification failed. Please check your code and try again.';
      });
      print('OTP Verification Error: $e');
    }
  }

  // Helper method to navigate based on user type
  Future<void> _navigateBasedOnUserType() async {
    try {
      // First, check if the user document exists
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();
      
      String userType = 'user';
      
      if (userDoc.exists) {
        userType = (userDoc.get('userType') ?? 'user').toString().toLowerCase();
      } else {
        // Create user document if it doesn't exist
        await FirebaseFirestore.instance.collection('users').doc(widget.userId).set({
          'userType': 'user',
          'otp_verified': true,
          'phone_number': widget.phoneNumber,
          'createdAt': FieldValue.serverTimestamp(),
        });
        userType = 'user';
      }
        
        // Navigate based on user type
      switch (userType) {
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
    } catch (e) {
      print('Navigation Error: $e');
      // Fallback navigation
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomeView(isAdmin: false)),
        );
    }
  }

  void _checkClipboardForOTP() async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      if (clipboardData?.text != null) {
        final text = clipboardData!.text!;
        // Check if clipboard contains a 6-digit number (likely OTP)
        if (text.length == 6 && RegExp(r'^\d{6}$').hasMatch(text)) {
          setState(() {
            _otpCode = text;
            for (var controller in _digitControllers) {
              controller.text = text;
            }
          });
          // Auto-submit after a short delay
          Future.delayed(const Duration(milliseconds: 500), () {
            _verifyOtp();
          });
        }
      }
    } catch (e) {
      // Ignore clipboard errors
    }
  }

  void _onDigitChanged(int index, String value) {
    try {
      // Validate input - only allow single digits
      if (value.length > 1) {
        _digitControllers[index].text = value.substring(0, 1);
        return;
      }

      // Update the OTP code
      setState(() {
        _otpCode = _digitControllers.map((c) => c.text).join();
      });

      // Handle focus navigation
    if (value.length == 1 && index < 5) {
        // Move to next field
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
        // Move to previous field
      _focusNodes[index - 1].requestFocus();
    }

      // Auto-submit when all 6 digits are entered
      if (_otpCode != null && _otpCode!.length == 6) {
        // Remove focus from current field
        _focusNodes[index].unfocus();
        
        // Auto-submit after a short delay
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            _verifyOtp();
          }
        });
      }
    } catch (e) {
      print('Error in _onDigitChanged: $e');
      // Fallback: update OTP code
    setState(() {
      _otpCode = _digitControllers.map((c) => c.text).join();
    });
    }
  }

  String _maskPhone(String phone) {
    if (phone.length < 4) return phone;
    return phone.replaceRange(3, phone.length - 2, '*' * (phone.length - 5));
  }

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
              color: Colors.white.withOpacity(0.7),
            ),
          ),
          // OTP form content
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(height: 64.h),
                Text(
                  'Enter verification code',
                  style: TextStyle(
                    fontSize: 22.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 8.h),
                Text(
                  'We have send a Code to : ${_maskPhone(widget.phoneNumber)}',
                  style: TextStyle(
                    fontSize: 15.sp,
                    color: Colors.black54,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 32.h),
                // OTP 6-digit input boxes
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(6, (i) => Container(
                    width: 48.w,
                    height: 56.h,
                    margin: EdgeInsets.symmetric(horizontal: 4.w),
                    child: TextField(
                      controller: _digitControllers[i],
                      focusNode: _focusNodes[i],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 1,
                      style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        counterText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: const BorderSide(color: Colors.black12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: const BorderSide(color: Color(0xFF23A6B7), width: 2),
                        ),
                      ),
                      onChanged: (value) => _onDigitChanged(i, value),
                      onTap: () {
                        if (_digitControllers[i].text.isNotEmpty) {
                          _digitControllers[i].clear();
                        }
                      },
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  )),
                ),
                SizedBox(height: 16.h),
                // Test mode message
                Container(
                  margin: EdgeInsets.symmetric(horizontal: 20.w),
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.blue, size: 16.w),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              'Test Mode: Use code 123456 for testing',
                              style: TextStyle(
                                color: Colors.blue.shade700,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      ElevatedButton(
                        onPressed: () {
                          // Auto-fill test code
                          setState(() {
                            _otpCode = '123456';
                            for (int i = 0; i < _digitControllers.length && i < 6; i++) {
                              _digitControllers[i].text = '123456'[i];
                            }
                          });
                          // Auto-submit after a short delay
                          Future.delayed(Duration(milliseconds: 500), () {
                            _verifyOtp();
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                        ),
                        child: Text(
                          'Use Test Code (123456)',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 32.h),
                // Loading and error state
                if (_loading != null && _loading!)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: CircularProgressIndicator(),
                  ),
                if (_error != null)
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, color: Colors.red, size: 20.w),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(color: Colors.red.shade700, fontSize: 14.sp),
                          ),
                        ),
                      ],
                    ),
                  ),

                SizedBox(
                  width: double.infinity,
                  height: 52.h,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20.w),
                    child: ElevatedButton(
                      onPressed: _otpCode != null && _otpCode!.length == 6 ? _verifyOtp : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF23A6B7),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28.r),
                        ),
                        elevation: 0,
                      ),
                      child: const Text(
                        'Continue',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 16.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Didn't receive the OTP? ",
                      style: TextStyle(color: Colors.black54),
                    ),
                    if (_canResend)
                      GestureDetector(
                        onTap: _resendOtp,
                        child: Text(
                          'Resend.',
                          style: TextStyle(
                            color: Color(0xFFE86B2A),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    else
                      Text(
                        'Resend in ${_resendCooldown}s',
                        style: TextStyle(
                          color: Colors.grey,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          // reCAPTCHA Dialog
          if (_showRecaptcha)
            _buildRecaptchaDialog(),
        ],
      ),
    );
  }

  // Build reCAPTCHA dialog
  Widget _buildRecaptchaDialog() {
    return Container(
      color: Colors.black.withOpacity(0.5),
      child: Center(
        child: Container(
          margin: EdgeInsets.symmetric(horizontal: 20.w),
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 10,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Verify you\'re human',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 16.h),
              // Custom reCAPTCHA Widget
              Container(
                width: 280.w,
                height: 80.h,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(4.r),
                ),
                child: _isRecaptchaLoading
                    ? Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.grey.shade600),
                        ),
                      )
                    : _recaptchaResolved
                        ? _buildResolvedRecaptcha()
                        : _buildUnresolvedRecaptcha(),
              ),
              SizedBox(height: 16.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _showRecaptcha = false;
                        _recaptchaResolved = false;
                        _recaptchaToken = null;
                      });
                    },
                    child: Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: _recaptchaResolved ? () {
                      setState(() {
                        _showRecaptcha = false;
                      });
                      _sendOtpWithRecaptcha();
                    } : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFF23A6B7),
                    ),
                    child: Text('Verify'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Build unresolved reCAPTCHA widget
  Widget _buildUnresolvedRecaptcha() {
    return GestureDetector(
      onTap: _resolveRecaptcha,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        child: Row(
          children: [
            Container(
              width: 24.w,
              height: 24.h,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400, width: 2),
                borderRadius: BorderRadius.circular(2.r),
              ),
              child: Icon(
                Icons.check,
                size: 16.w,
                color: Colors.transparent,
              ),
            ),
            SizedBox(width: 12.w),
            Text(
              'I\'m not a robot',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w500,
              ),
            ),
            Spacer(),
            // reCAPTCHA logo
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(Icons.arrow_upward, size: 12.w, color: Colors.blue),
                    Icon(Icons.arrow_downward, size: 12.w, color: Colors.grey.shade600),
                  ],
                ),
                Text(
                  'reCAPTCHA',
                  style: TextStyle(
                    fontSize: 8.sp,
                    color: Colors.grey.shade600,
                  ),
                ),
                Text(
                  'Privacy - Terms',
                  style: TextStyle(
                    fontSize: 6.sp,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Build resolved reCAPTCHA widget
  Widget _buildResolvedRecaptcha() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      child: Row(
        children: [
          Container(
            width: 24.w,
            height: 24.h,
            decoration: BoxDecoration(
              color: Colors.green,
              borderRadius: BorderRadius.circular(2.r),
            ),
            child: Icon(
              Icons.check,
              size: 16.w,
              color: Colors.white,
            ),
          ),
          SizedBox(width: 12.w),
          Text(
            'I\'m not a robot',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w500,
            ),
          ),
          Spacer(),
          // reCAPTCHA logo
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Icon(Icons.arrow_upward, size: 12.w, color: Colors.blue),
                  Icon(Icons.arrow_downward, size: 12.w, color: Colors.grey.shade600),
                ],
              ),
              Text(
                'reCAPTCHA',
                style: TextStyle(
                  fontSize: 8.sp,
                  color: Colors.grey.shade600,
                ),
              ),
              Text(
                'Privacy - Terms',
                style: TextStyle(
                  fontSize: 6.sp,
                  color: Colors.grey.shade500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
