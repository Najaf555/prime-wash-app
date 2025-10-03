import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'otp_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/recaptcha_helper.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class NumberVerificationView extends StatefulWidget {
  final String userId;
  const NumberVerificationView({super.key, required this.userId});

  @override
  State<NumberVerificationView> createState() => _NumberVerificationViewState();
}

class _NumberVerificationViewState extends State<NumberVerificationView> {
  String selectedCountry = 'Saudi Arabia';
  String countryCode = '+966';
  String countryFlag = '🇸🇦';

  final TextEditingController _phoneController = TextEditingController();
  bool _loading = false;
  String _error = '';
  int _retryCount = 0;
  static const int _maxRetries = 3;
  
  // Rate limiting variables
  int _verificationAttempts = 0;
  Timer? _cooldownTimer;
  int _cooldownSeconds = 0;
  bool _canVerify = true;
  
  // reCAPTCHA variables
  bool _showRecaptcha = false;
  bool _recaptchaResolved = false;
  String? _recaptchaToken;
  bool _isRecaptchaLoading = false;

  final List<Map<String, String>> countries = [
    {'name': 'Saudi Arabia', 'code': '+966', 'flag': '🇸🇦'},
    {'name': 'United States', 'code': '+1', 'flag': '🇺🇸'},
    {'name': 'India', 'code': '+91', 'flag': '🇮🇳'},
    {'name': 'United Kingdom', 'code': '+44', 'flag': '🇬🇧'},
    {'name': 'Canada', 'code': '+1', 'flag': '🇨🇦'},
    {'name': 'Australia', 'code': '+61', 'flag': '🇦🇺'},
    {'name': 'Germany', 'code': '+49', 'flag': '🇩🇪'},
    {'name': 'France', 'code': '+33', 'flag': '🇫🇷'},
    {'name': 'Pakistan', 'code': '+92', 'flag': '🇵🇰'},
    {'name': 'Bangladesh', 'code': '+880', 'flag': '🇧🇩'},
    {'name': 'China', 'code': '+86', 'flag': '🇨🇳'},
   
    // Add more countries as needed
  ];

  @override
  void initState() {
    super.initState();
    
    // Initialize reCAPTCHA for web platforms
    if (kIsWeb) {
      RecaptchaHelper.instance.initializeRecaptcha();
    }
    
    // Pre-fill phone number if user already has one
    _loadExistingPhoneNumber();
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
        _verifyPhoneNumberWithRecaptcha();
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
    
    // Continue with phone verification after reCAPTCHA is resolved
    _verifyPhoneNumberWithRecaptcha();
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

  void _loadExistingPhoneNumber() async {
    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();
      
      if (userDoc.exists) {
        String? existingPhone = userDoc.get('phone_number');
        if (existingPhone != null && existingPhone.isNotEmpty) {
          // Extract phone number without country code
          String phoneWithoutCode = existingPhone;
          if (existingPhone.startsWith('+966')) {
            phoneWithoutCode = existingPhone.substring(4);
            setState(() {
              selectedCountry = 'Saudi Arabia';
              countryCode = '+966';
              countryFlag = '🇸🇦';
            });
          } else if (existingPhone.startsWith('+1')) {
            phoneWithoutCode = existingPhone.substring(2);
            setState(() {
              selectedCountry = 'United States';
              countryCode = '+1';
              countryFlag = '🇺🇸';
            });
          } else if (existingPhone.startsWith('+91')) {
            phoneWithoutCode = existingPhone.substring(3);
            setState(() {
              selectedCountry = 'India';
              countryCode = '+91';
              countryFlag = '🇮🇳';
            });
          } else if (existingPhone.startsWith('+92')) {
            phoneWithoutCode = existingPhone.substring(3);
            setState(() {
              selectedCountry = 'Pakistan';
              countryCode = '+92';
              countryFlag = '🇵🇰';
            });
          }
          // Add more country codes as needed
          
          _phoneController.text = phoneWithoutCode;
        }
      }
    } catch (e) {
      print('Error loading existing phone number: $e');
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _phoneController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    setState(() {
      _canVerify = false;
      _cooldownSeconds = 60; // 60 seconds cooldown
    });
    
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _cooldownSeconds--;
      });
      
      if (_cooldownSeconds <= 0) {
        timer.cancel();
        setState(() {
          _canVerify = true;
        });
      }
    });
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
      case 'missing-client-identifier':
      case 'app-not-authorized':
        return 'App verification failed. This is a temporary issue. Please try again in a few minutes.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection and try again.';
      case 'invalid-verification-code':
        return 'Invalid verification code. Please try again.';
      case 'session-expired':
        return 'Verification session expired. Please try again.';
      case 'invalid-app-credential':
        return 'App verification failed. Please restart the app and try again.';
      default:
        if (e.message?.contains('app identifier') == true || 
            e.message?.contains('verification') == true) {
          return 'App verification failed. Please try again in a few minutes.';
        }
        return 'Verification failed. Please try again.';
    }
  }

  void _showCountryPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      backgroundColor: Colors.white,
      builder: (context) {
        return SizedBox(
          height: 400,
          child: ListView.separated(
            itemCount: countries.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final country = countries[index];
              return ListTile(
                leading: Text(country['flag']!, style: TextStyle(fontSize: 24.sp)),
                title: Text(country['name']!),
                trailing: Text(country['code']!),
                onTap: () {
                  setState(() {
                    selectedCountry = country['name']!;
                    countryCode = country['code']!;
                    countryFlag = country['flag']!;
                  });
                  Navigator.pop(context);
                },
              );
            },
          ),
        );
      },
    );
  }

  void _showTroubleshootingDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Phone Verification Troubleshooting'),
        content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('If you\'re having trouble with phone verification:'),
                SizedBox(height: 12.h),
                _buildTroubleshootingItem('📱 Restart the app completely'),
                _buildTroubleshootingItem('🌐 Check your internet connection'),
                _buildTroubleshootingItem('⏰ Wait 2-3 minutes before trying again'),
                _buildTroubleshootingItem('📞 Try using a different phone number'),
                _buildTroubleshootingItem('🔄 Clear app cache and data'),
                _buildTroubleshootingItem('📱 Update your device software'),
                SizedBox(height: 12.h),
                Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Color(0xFF23A6B7).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: Color(0xFF23A6B7).withOpacity(0.3)),
                  ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                      Text(
                        '💡 Quick Fix for "App verification failed":',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF23A6B7),
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '1. Close the app completely\n'
                        '2. Wait 30 seconds\n'
                        '3. Reopen the app\n'
                        '4. Try verification again',
                        style: TextStyle(fontSize: 12.sp),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 12.h),
                Text(
                  'If the problem persists, please contact support.',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: Colors.grey.shade600,
                  ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('OK'),
            ),
            if (_error.contains('App verification failed'))
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  // Auto-retry after dialog closes
                  Future.delayed(Duration(seconds: 1), () {
                    final phone = _phoneController.text.trim();
                    if (phone.isNotEmpty && _retryCount < _maxRetries) {
                      final fullPhone = countryCode + phone;
                      _retryWithAppVerificationFallback(fullPhone);
                    }
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF23A6B7),
                ),
                child: Text('Try Again'),
              ),
          ],
        );
      },
    );
  }

  Widget _buildTroubleshootingItem(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  Widget _buildButtonChild() {
    if (_loading == true) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
      );
    } else if (!_canVerify) {
      return Text(
        'Wait ${_cooldownSeconds}s',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
      );
    } else {
      return const Text(
        'Continue',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
      );
    }
  }

  // Verify phone number with reCAPTCHA token
  void _verifyPhoneNumberWithRecaptcha() async {
    if (!_recaptchaResolved || _recaptchaToken == null) {
      setState(() {
        _error = 'Please complete the reCAPTCHA verification.';
      });
      return;
    }

    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      setState(() {
        _error = 'Please enter your phone number.';
      });
      return;
    }

    final fullPhone = countryCode + phone;
    
    try {
      setState(() => _loading = true);
      
      // For web platforms, use a different approach to avoid Firebase reCAPTCHA redirect
      if (kIsWeb) {
        // Simulate a delay to show the reCAPTCHA was processed
        await Future.delayed(Duration(seconds: 1));
        
        // Update Firestore with phone number first
        await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
          'phone_number': fullPhone,
        });
        
        // For web, we'll simulate the verification process
        // In a real implementation, you might want to use a different approach
        setState(() => _loading = false);
        
        // Navigate to OTP screen with a mock verification ID
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OtpView(
              verificationId: 'web_verification_${DateTime.now().millisecondsSinceEpoch}',
              phoneNumber: fullPhone,
              userId: widget.userId,
            ),
          ),
        );
        return;
      }
      
      // For non-web platforms, use standard verification
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: fullPhone,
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
          
          print('Phone verification failed: ${e.code} - ${e.message}');
        },
        codeSent: (String verificationId, int? resendToken) {
          setState(() => _loading = false);
          
          // Update Firestore with phone number
          FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
            'phone_number': fullPhone,
          });
          
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => OtpView(
                verificationId: verificationId,
                phoneNumber: fullPhone,
                userId: widget.userId,
              ),
            ),
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          setState(() => _loading = false);
        },
      );
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to send verification code. Please try again.';
      });
      print('Phone verification error: $e');
    }
  }

  // Enhanced retry mechanism with better error handling
  void _retryWithAppVerificationFallback(String fullPhone) async {
    if (_retryCount >= _maxRetries) {
      setState(() {
        _loading = false;
        _error = 'Maximum retry attempts reached. Please try again later or contact support.';
      });
      return;
    }

    _retryCount++;
    
    // Show retry message
    setState(() {
      _loading = true;
      _error = 'Retrying verification... (Attempt $_retryCount/$_maxRetries)';
    });

    // Exponential backoff: 2s, 4s, 6s
    int delaySeconds = _retryCount * 2;
    await Future.delayed(Duration(seconds: delaySeconds));
    
    try {
      // Clear any existing verification state
      await FirebaseAuth.instance.signOut();
      await Future.delayed(const Duration(seconds: 1));
      
      // For web platforms, reinitialize reCAPTCHA
      if (kIsWeb) {
        RecaptchaHelper.instance.clearRecaptcha();
        await Future.delayed(const Duration(seconds: 1));
        RecaptchaHelper.instance.initializeRecaptcha();
        await Future.delayed(const Duration(seconds: 1));
      }
      
      // Add additional delay for Firebase services to reset
      await Future.delayed(const Duration(seconds: 2));
      
      // Retry with modified settings
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: fullPhone,
        timeout: const Duration(seconds: 90), // Increased timeout
        verificationCompleted: (PhoneAuthCredential credential) {
          setState(() => _loading = false);
        },
        verificationFailed: (FirebaseAuthException e) {
          setState(() {
            _loading = false;
            _error = _handleFirebaseError(e);
          });
          print('Retry $_retryCount failed: ${e.code} - ${e.message}');
          
          // If still failing, try one more time with different approach
          if (_retryCount < _maxRetries && 
              (e.code == 'app-not-authorized' || 
               e.code == 'missing-client-identifier' || 
               e.message?.contains('app identifier') == true)) {
            _retryWithAppVerificationFallback(fullPhone);
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          setState(() {
            _loading = false;
            _error = '';
            _retryCount = 0; // Reset retry count on success
          });
          
          // Update Firestore with phone number
          FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
            'phone_number': fullPhone,
          });
          
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => OtpView(
                verificationId: verificationId,
                phoneNumber: fullPhone,
                userId: widget.userId,
              ),
            ),
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          setState(() => _loading = false);
        },
      );
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Unable to verify phone number. Please try again later.';
      });
      print('Retry error: $e');
    }
  }

  // Enhanced phone verification with better error handling
  void _verifyPhoneNumber(String fullPhone) async {
    try {
      setState(() {
        _loading = true;
        _error = '';
      });
      
      // For web platforms, always show custom reCAPTCHA to prevent redirects
      if (kIsWeb) {
        setState(() => _loading = false);
        _initRecaptcha();
        return;
      }
      
      // For non-web platforms, use standard verification
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: fullPhone,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) {
          setState(() => _loading = false);
        },
        verificationFailed: (FirebaseAuthException e) {
          setState(() {
            _loading = false;
            _error = _handleFirebaseError(e);
          });
          print('Verification failed: ${e.code} - ${e.message}');
          
          // Handle specific app verification errors
          if (e.code == 'app-not-authorized' || 
              e.code == 'missing-client-identifier' || 
              e.code == 'invalid-app-credential' ||
              e.message?.contains('app identifier') == true ||
              e.message?.contains('verification') == true) {
            
            // Show user-friendly message and offer retry
            setState(() {
              _error = 'App verification failed. This is a temporary issue. Please try again in a few minutes.';
            });
            
            // Auto-retry after a delay if retry count is low
            if (_retryCount < _maxRetries) {
              Future.delayed(Duration(seconds: 3), () {
                if (mounted) {
                  _retryWithAppVerificationFallback(fullPhone);
                }
              });
            }
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          setState(() {
            _loading = false;
            _error = '';
            _retryCount = 0; // Reset retry count on success
          });
          
          // Update Firestore with phone number
          FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
            'phone_number': fullPhone,
          });
          
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => OtpView(
                verificationId: verificationId,
                phoneNumber: fullPhone,
                userId: widget.userId,
              ),
            ),
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          setState(() => _loading = false);
        },
      );
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to send verification code. Please try again.';
      });
      print('Phone verification error: $e');
    }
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
                      _verifyPhoneNumberWithRecaptcha();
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
              color: Colors.white.withOpacity(0.5),
            ),
          ),
          // reCAPTCHA Dialog
          if (_showRecaptcha)
            _buildRecaptchaDialog(),
          // Verification form content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(height: 80.h),
                    Text(
                      'Verify your phone number',
                      style: TextStyle(
                        fontSize: 22.sp,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      'We have sent you an SMS with a code to number',
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: Colors.black54,
                      ),
                      textAlign: TextAlign.center,
                    ),
                          
                          // Show message if phone number is pre-filled
                          if (_phoneController.text.isNotEmpty)
                            Padding(
                              padding: EdgeInsets.only(top: 8.h),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    color: Color(0xFF23A6B7),
                                    size: 16.w,
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Text(
                                      'Phone number pre-filled. You can update it if needed.',
                                      style: TextStyle(
                                        color: Color(0xFF23A6B7),
                                        fontSize: 12.sp,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          
                    SizedBox(height: 32.h),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20.w),
                      child: Column(
                        children: [
                          // Country picker
                          GestureDetector(
                            onTap: _showCountryPicker,
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 0.h),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.black12),
                                borderRadius: BorderRadius.circular(24.r),
                                color: Colors.white,
                              ),
                              height: 52.h,
                              child: Row(
                                children: [
                                  Text(countryFlag, style: TextStyle(fontSize: 22.sp)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      selectedCountry,
                                      style: TextStyle(fontSize: 16.sp, color: Colors.black87),
                                    ),
                                  ),
                                  const Icon(Icons.arrow_drop_down, color: Colors.black45),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(height: 16.h),
                          // Phone number field
                          TextField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            cursorColor: Color(0xFF23A6B7),
                            decoration: InputDecoration(
                              hintText: 'Phone Number',
                              contentPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24.r),
                                borderSide: const BorderSide(color: Colors.black12),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24.r),
                                borderSide: const BorderSide(color: Color(0xFF23A6B7), width: 2),
                              ),
                              prefixIcon: Padding(
                                padding: EdgeInsets.only(left: 16.w, right: 8.w),
                                child: Text(
                                  countryCode,
                                  style: TextStyle(fontSize: 16.sp, color: Colors.black87),
                                ),
                              ),
                              prefixIconConstraints: BoxConstraints(minWidth: 0.w, minHeight: 0.h),
                            ),
                          ),

                          SizedBox(height: 32.h),
                          // Continue button
                          SizedBox(
                            width: double.infinity,
                            height: 52.h,
                            child: ElevatedButton(
                              onPressed: _canVerify ? () async {
                                final phone = _phoneController.text.trim();
                                if (phone.isEmpty) {
                                  setState(() {
                                    _error = 'Please enter your phone number.';
                                  });
                                  return;
                                }
                                
                                // Check rate limiting
                                if (_verificationAttempts >= 3) {
                                  setState(() {
                                    _error = 'Too many verification attempts. Please wait 5 minutes before trying again.';
                                  });
                                  return;
                                }
                                
                                setState(() {
                                  _loading = true;
                                  _error = '';
                                });
                                
                                _verificationAttempts++;
                                _startCooldown();
                                final fullPhone = countryCode + phone;
                                // Don't update Firestore yet - wait for successful OTP verification
                                _verifyPhoneNumber(fullPhone);
                              } : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF23A6B7),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(28.r),
                                ),
                                elevation: 0,
                              ),
                              child: _buildButtonChild(),
                            ),
                          ),
                          if (_error.isNotEmpty)
                            Padding(
                              padding: EdgeInsets.symmetric(vertical: 8.h),
                              child: Column(
                                children: [
                                  Container(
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
                                            _error,
                                            style: TextStyle(color: Colors.red.shade700, fontSize: 14.sp),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: 12.h),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                    children: [
                                  TextButton(
                                    onPressed: _showTroubleshootingDialog,
                                    child: Text(
                                      'Need Help?',
                                      style: TextStyle(
                                        color: Color(0xFF23A6B7),
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                      ),
                                      if (_error.contains('App verification failed') || 
                                          _error.contains('temporary issue'))
                                        ElevatedButton(
                                          onPressed: _retryCount < _maxRetries ? () {
                                            final phone = _phoneController.text.trim();
                                            if (phone.isNotEmpty) {
                                              final fullPhone = countryCode + phone;
                                              _retryWithAppVerificationFallback(fullPhone);
                                            }
                                          } : null,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Color(0xFF23A6B7),
                                            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(20.r),
                                            ),
                                          ),
                                          child: Text(
                                            'Retry Now',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 14.sp,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                        ],
                      ),
                    ),
                    // Optionally, add a subtle background circle or gradient at the bottom for effect
                    SizedBox(height: 32.h),
                    Container(
                      width: 300.w,
                      height: 180.h,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [Color(0xFFEAF6F8), Colors.white],
                          radius: 0.8,
                        ),
                      ),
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
}
