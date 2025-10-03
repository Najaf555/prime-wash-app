import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// import '../services/payment_service.dart'; // No longer needed
import 'payment_confirmation.dart';

class PaymentMethodView extends StatefulWidget {
  final String userId;
  final String? packageName;
  final String? packagePrice;
  final String? packageDescription;
  final List<String>? packageFeatures;
  final String? packageId;
  // Booking data
  final DateTime? startDate;
  final DateTime? endDate;
  final int? selectedDay;
  final List<int>? selectedDays;
  final List<String>? selectedDayNames;
  final int? selectedTime;
  final Map<String, dynamic>? selectedTimeSlot;
  final String? location;
  final String? selectedLocationId;
  final Map<String, dynamic>? locationData;
  final bool? autoRenew;
  final String? selectedVehicleType;
  final int? vehicleQuantity;
  final double? totalCost;
  
  const PaymentMethodView({
    super.key,
    required this.userId,
    // Package data (optional)
    this.packageName,
    this.packagePrice,
    this.packageDescription,
    this.packageFeatures,
    this.packageId,
    // Booking data (optional)
    this.startDate,
    this.endDate,
    this.selectedDay,
    this.selectedDays,
    this.selectedDayNames,
    this.selectedTime,
    this.selectedTimeSlot,
    this.location,
    this.selectedLocationId,
    this.locationData,
    this.autoRenew,
    this.selectedVehicleType,
    this.vehicleQuantity,
    this.totalCost,
  });

  @override
  State<PaymentMethodView> createState() => _PaymentMethodViewState();
}

class _PaymentMethodViewState extends State<PaymentMethodView> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _cardNumberController = TextEditingController();
  final TextEditingController _expiryMonthController = TextEditingController();
  final TextEditingController _expiryYearController = TextEditingController();
  final TextEditingController _cvcController = TextEditingController();
  final TextEditingController _zipController = TextEditingController();
  
  bool _isProcessing = false;
  bool _termsAccepted = false;
  String _selectedCountry = 'Saudi Arabia';

  @override
  void initState() {
    super.initState();
    // Auto-fill user data from Firebase
    _loadUserData();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _cardNumberController.dispose();
    _expiryMonthController.dispose();
    _expiryYearController.dispose();
    _cvcController.dispose();
    _zipController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    try {
      // Fetch user data from Firebase users collection
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();
      
      if (userDoc.exists) {
        final userData = userDoc.data() as Map<String, dynamic>?;
        if (userData != null) {
          setState(() {
            // Auto-fill name and email from user data
            _fullNameController.text = userData['fullName'] ?? '';
            _emailController.text = userData['email'] ?? '';
          });
        }
      }
    } catch (e) {
      print('Error loading user data: $e');
      // Don't show error to user as this is just auto-fill functionality
    }
  }

  /// Converts package price or total cost to amount in cents for Stripe
  int _parsePackagePrice(String? packagePrice) {
    // If total cost is available, use that instead of package price
    if (widget.totalCost != null && widget.totalCost! > 0) {
      return (widget.totalCost! * 100).round(); // Convert to cents
    }
    
    if (packagePrice == null || packagePrice.isEmpty) {
      return 5000; // Default $50.00 in cents
    }
    
    // Remove currency symbols and whitespace
    String cleanPrice = packagePrice.replaceAll(RegExp(r'[^\d.]'), '');
    
    try {
      double price = double.parse(cleanPrice);
      return (price * 100).round(); // Convert to cents
    } catch (e) {
      print('Error parsing package price: $e');
      return 5000; // Default $50.00 in cents
    }
  }

  /// Handles navigation to the next screen without payment processing
  Future<void> _continueToNextScreen() async {
    if (!_termsAccepted) {
      _showErrorSnackBar('Please accept the terms and conditions');
      return;
    }

    // Validate that all required fields are filled
    if (_fullNameController.text.trim().isEmpty) {
      _showErrorSnackBar('Please enter your full name');
      return;
    }
    
    if (_emailController.text.trim().isEmpty) {
      _showErrorSnackBar('Please enter your email');
      return;
    }
    
    if (_cardNumberController.text.trim().isEmpty) {
      _showErrorSnackBar('Please enter your card number');
      return;
    }
    
    if (_expiryMonthController.text.trim().isEmpty) {
      _showErrorSnackBar('Please enter expiry month');
      return;
    }
    
    if (_expiryYearController.text.trim().isEmpty) {
      _showErrorSnackBar('Please enter expiry year');
      return;
    }
    
    if (_cvcController.text.trim().isEmpty) {
      _showErrorSnackBar('Please enter CVC');
      return;
    }
    
    if (_zipController.text.trim().isEmpty) {
      _showErrorSnackBar('Please enter ZIP code');
      return;
    }

    setState(() {
      _isProcessing = true; // Show loading state while navigating
    });

    try {
      // Log the data being passed to ensure it's correct
      print('=== Payment Method Data ===');
      print('User ID: ${widget.userId}');
      print('Package Name: ${widget.packageName}');
      print('Package Price: ${widget.packagePrice}');
      print('Customer Name: ${_fullNameController.text.trim()}');
      print('Customer Email: ${_emailController.text.trim()}');
      print('Card Number: ${_cardNumberController.text.trim().replaceAll(' ', '').substring(0, 4)}****${_cardNumberController.text.trim().replaceAll(' ', '').substring(_cardNumberController.text.trim().replaceAll(' ', '').length - 4)}');
      print('Amount in cents: ${_parsePackagePrice(widget.packagePrice)}');
      print('=======================');
      
      // Navigate to the next screen without creating Stripe transactions
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => PaymentConfirmationView(
              userId: widget.userId,
              paymentData: {
                'success': true,
                'message': 'Payment method added successfully',
                                  'transactionData': {
                    'email': _emailController.text.trim(),
                    'fullName': _fullNameController.text.trim(),
                    'amount': _parsePackagePrice(widget.packagePrice),
                    'cardLast4': _cardNumberController.text.trim().replaceAll(' ', '').substring(_cardNumberController.text.trim().replaceAll(' ', '').length - 4),
                    'cardNumber': _cardNumberController.text.trim().replaceAll(' ', ''),
                    'expiryMonth': _expiryMonthController.text.trim(),
                    'expiryYear': _expiryYearController.text.trim(),
                    'cvc': _cvcController.text.trim(),
                    'zipCode': _zipController.text.trim(),
                    'paymentIntentId': 'demo_${DateTime.now().millisecondsSinceEpoch}',
                  },
                'transactionId': 'demo_${DateTime.now().millisecondsSinceEpoch}',
                'amount': _parsePackagePrice(widget.packagePrice),
                'currency': 'USD',
                'status': 'pending',
              },
              packageName: widget.packageName,
              packagePrice: widget.packagePrice,
              packageDescription: widget.packageDescription,
              packageFeatures: widget.packageFeatures,
              packageId: widget.packageId,
              startDate: widget.startDate,
              endDate: widget.endDate,
              selectedDay: widget.selectedDay,
              selectedDays: widget.selectedDays,
              selectedDayNames: widget.selectedDayNames,
              selectedTime: widget.selectedTime,
              selectedTimeSlot: widget.selectedTimeSlot,
              location: widget.location,
              selectedLocationId: widget.selectedLocationId,
              locationData: widget.locationData,
              autoRenew: widget.autoRenew,
              selectedVehicleType: widget.selectedVehicleType,
              vehicleQuantity: widget.vehicleQuantity,
              totalCost: widget.totalCost,
            ),
          ),
        );
      }
    } catch (e) {
      _showErrorSnackBar('Failed to proceed: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false; // Hide loading state after navigation
        });
      }
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Padding(
          padding: EdgeInsets.only(left: 12.w),
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 44.w,
              height: 44.h,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black26, width: 1.w),
                color: Colors.white,
              ),
              child: Center(
                child: Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black, size: 22.sp),
              ),
            ),
          ),
        ),
        title: Text('Payment methods', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18.sp)),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(1.h),
          child: Container(
            width: double.infinity,
            height: 1.h,
            color: Colors.black12,
          ),
        ),
      ),
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.only(bottom: 24.h),
          child: Column(
            children: [
              SizedBox(height: 8.h),
              // Custom Stepper
              Center(
                child: SizedBox(
                  width: 260.w,
                  child: Column(
                    children: [
                      SizedBox(
                        height: 16.h,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _StepperCircle(isFilled: true, isCheck: true, size: 16.r),
                            Expanded(
                              child: Container(
                                height: 2.h,
                                color: const Color(0xFFE86B2A),
                              ),
                            ),
                            _StepperCircle(isFilled: false, isCheck: false, size: 16.r),
                            Expanded(
                              child: Container(
                                height: 2.h,
                                color: const Color(0xFFE86B2A),
                              ),
                            ),
                            _StepperCircle(isFilled: true, isCheck: false, size: 16.r),
                          ],
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Booking',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11.sp, color: Colors.black54),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'Payment',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.sp, color: Colors.black),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'Confirmation',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11.sp, color: Colors.black54),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // Add credit card image below the stepper
              SizedBox(height: 24.h),
              Center(
                child: Image.asset(
                  'assets/images/creditcard.png',
                  width: 330.w,
                  height: 218.h,
                  fit: BoxFit.contain,
                ),
              ),
              SizedBox(height: 12.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Payment Method',
                      style: TextStyle(
                        fontSize: 24.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    // Card information
                    Text('Card information', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 15.sp)),
                    SizedBox(height: 10.h),
                    _OutlinedTextField(
                      controller: _fullNameController,
                      hint: 'Full Name',
                      textColor: Color(0xFF28A9BF),
                    ),
                    // Email field is hidden but still auto-filled from Firebase
                    // SizedBox(height: 12.h),
                    // _OutlinedTextField(
                    //   controller: _emailController,
                    //   hint: 'Email Address',
                    //   textColor: Color(0xFF28A9BF),
                    //   keyboardType: TextInputType.emailAddress,
                    // ),
                    SizedBox(height: 12.h),
                    // Number input with card icons as suffix
                    _OutlinedTextField(
                      controller: _cardNumberController,
                      hint: 'Number',
                      textColor: Color(0xFF28A9BF),
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(16),
                        _CardNumberFormatter(),
                      ],
                      suffix: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset('assets/images/visa.png', width: 22.w, height: 16.h),
                          SizedBox(width: 4.w),
                          Image.asset('assets/images/mastercard.png', width: 22.w, height: 16.h),
                          SizedBox(width: 4.w),
                          Image.asset('assets/images/amex.png', width: 22.w, height: 16.h),
                          SizedBox(width: 4.w),
                          Image.asset('assets/images/discover.png', width: 22.w, height: 16.h),
                        ],
                      ),
                    ),
                    SizedBox(height: 12.h),
                    // MM/YY and CVC combined input
                    _CardDateCvcField(
                      expiryMonthController: _expiryMonthController,
                      expiryYearController: _expiryYearController,
                      cvcController: _cvcController,
                    ),
                    SizedBox(height: 22.h),
                    // Country or region
                    Text('Country or region', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 15.sp)),
                    SizedBox(height: 10.h),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 12.w),
                      decoration: BoxDecoration(
                        border: Border.all(color: Color(0xFF23A6B7), width: 1.5.w),
                        borderRadius: BorderRadius.circular(22.r),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedCountry,
                          items: [
                            DropdownMenuItem(value: 'Saudi Arabia', child: Text('Saudi Arabia', style: TextStyle(color: Color(0xFF28A9BF)))),
                            DropdownMenuItem(value: 'Canada', child: Text('Canada', style: TextStyle(color: Color(0xFF28A9BF)))),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _selectedCountry = value!;
                            });
                          },
                        ),
                      ),
                    ),
                    SizedBox(height: 12.h),
                    _OutlinedTextField(
                      controller: _zipController,
                      hint: 'ZIP',
                      textColor: Color(0xFF28A9BF),
                      keyboardType: TextInputType.number,
                    ),
                    SizedBox(height: 18.h),
                    // Terms & continue switch
                    Row(
                      children: [
                        Transform.scale(
                          scale: 0.85,
                          child: Checkbox(
                            value: _termsAccepted,
                            onChanged: (value) {
                              setState(() {
                                _termsAccepted = value ?? false;
                              });
                            },
                            activeColor: Color(0xFFE86B2A),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4.r)),
                          ),
                        ),
                        Text('Terms & continue', style: TextStyle(fontSize: 14.sp)),
                        Icon(Icons.keyboard_arrow_down, size: 18.sp, color: Colors.black45),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    // Divider with text
                    Row(
                      children: [
                        Expanded(child: Divider(thickness: 1.h, color: Colors.black12)),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8.w),
                          child: Text('Pay with card Or', style: TextStyle(fontSize: 13.sp, color: Colors.black38)),
                        ),
                        Expanded(child: Divider(thickness: 1.h, color: Colors.black12)),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    // Apple Pay button
                    _PayButton(
                      icon: Icons.apple,
                      label: 'Apple pay',
                    ),
                    SizedBox(height: 10.h),
                    // Google Pay button
                    _PayButton(
                      icon: Icons.g_mobiledata,
                      label: 'Google Pay',
                    ),
                    SizedBox(height: 18.h),
                    // Next button
                    SizedBox(
                      width: double.infinity,
                      height: 48.h,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Color(0xFFE86B2A),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
                        ),
                        onPressed: _isProcessing ? null : _continueToNextScreen,
                        child: _isProcessing
                            ? SizedBox(
                                width: 20.w,
                                height: 20.h,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.w,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : Text('Next', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ),
                    SizedBox(height: 18.h),
                    SizedBox(height: 32.h),
                    // Test card helper button
                    Container(
                      margin: EdgeInsets.symmetric(horizontal: 20.w),
                      child: Column(
                        children: [
                          ElevatedButton.icon(
                            onPressed: () {
                              // Auto-fill only card-related fields with successful test card details
                              setState(() {
                                // Keep existing name and email (don't overwrite user data)
                                _cardNumberController.text = '4242424242424242';
                                _expiryMonthController.text = '12';
                                _expiryYearController.text = '25';
                                _cvcController.text = '123';
                                _zipController.text = '12345';
                                _termsAccepted = true;
                              });
                              _showSuccessSnackBar('Successful test card details filled! Name and email preserved.');
                            },
                            icon: Icon(Icons.check_circle, color: Colors.white, size: 16.w),
                            label: Text(
                              'Fill Successful Test Card',
                              style: TextStyle(color: Colors.white, fontSize: 14.sp),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24.r),
                              ),
                            ),
                          ),
                          SizedBox(height: 8.h),
                          ElevatedButton.icon(
                        onPressed: () {
                              // Auto-fill only card-related fields with declined test card details
                              setState(() {
                                // Keep existing name and email (don't overwrite user data)
                                _cardNumberController.text = '4000000000000002';
                                _expiryMonthController.text = '12';
                                _expiryYearController.text = '25';
                                _cvcController.text = '123';
                                _zipController.text = '12345';
                                _termsAccepted = true;
                              });
                              _showSuccessSnackBar('Declined test card details filled! Name and email preserved.');
                            },
                            icon: Icon(Icons.cancel, color: Colors.white, size: 16.w),
                            label: Text(
                              'Fill Declined Test Card',
                              style: TextStyle(color: Colors.white, fontSize: 14.sp),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24.r),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 16.h),
                    // Test card information
                    Container(
                      margin: EdgeInsets.symmetric(horizontal: 20.w),
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.info_outline, color: Colors.orange, size: 20.w),
                              SizedBox(width: 8.w),
                              Text(
                                'Test Cards',
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.orange.shade700,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            'Use these test cards to simulate different payment scenarios:',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.orange.shade600,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            '• 4242424242424242 - Successful payment',
                            style: TextStyle(fontSize: 11.sp, color: Colors.orange.shade600),
                          ),
                          Text(
                            '• 4000000000000002 - Declined payment',
                            style: TextStyle(fontSize: 11.sp, color: Colors.orange.shade600),
                    ),
                          Text(
                            '• 4000002500003155 - Requires 3D Secure',
                            style: TextStyle(fontSize: 11.sp, color: Colors.orange.shade600),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 16.h),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Card number formatter
class _CardNumberFormatter extends TextInputFormatter {
  // Helper method to format card number with spaces
  String _formatCardNumber(String cardNumber) {
    final cleaned = cardNumber.replaceAll(' ', '');
    final buffer = StringBuffer();
    for (int i = 0; i < cleaned.length; i++) {
      if (i > 0 && i % 4 == 0) {
        buffer.write(' ');
      }
      buffer.write(cleaned[i]);
    }
    return buffer.toString();
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) {
      return newValue;
    }
    
    final text = newValue.text.replaceAll(' ', '');
    final formatted = _formatCardNumber(text);
    
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _StepperCircle extends StatelessWidget {
  final bool isFilled;
  final bool isCheck;
  final double size;
  const _StepperCircle({required this.isFilled, this.isCheck = false, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isFilled ? const Color(0xFFE86B2A) : Colors.white,
        border: Border.all(color: const Color(0xFFE86B2A), width: 3.w),
        shape: BoxShape.circle,
      ),
      child: isCheck
          ? Icon(Icons.check, color: Colors.white, size: 12)
          : null,
    );
  }
}

// Helper widgets for outlined text field and pay button
class _OutlinedTextField extends StatelessWidget {
  final String hint;
  final EdgeInsetsGeometry? padding;
  final Color? textColor;
  final Widget? suffix;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  const _OutlinedTextField({
    required this.hint,
    this.padding,
    this.textColor,
    this.suffix,
    this.controller,
    this.keyboardType,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        style: TextStyle(color: textColor ?? Colors.black),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: textColor ?? Colors.black),
          contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(22.r),
            borderSide: BorderSide(color: Color(0xFF23A6B7), width: 1.5.w),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(22.r),
            borderSide: BorderSide(color: Color(0xFF23A6B7), width: 2.w),
          ),
          suffixIcon: suffix != null
              ? Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: suffix,
                )
              : null,
          suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        ),
      ),
    );
  }
}

class _PayButton extends StatelessWidget {
  final IconData icon;
  final String label;
  const _PayButton({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 44.h,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: Color(0xFFFFA500), width: 1.5.w),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22.r)),
          backgroundColor: const Color(0xFFFFF3E6),
        ),
        icon: Icon(icon, color: Colors.black, size: 26.sp),
        label: Text(label, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black, fontSize: 16.sp)),
        onPressed: () {},
      ),
    );
  }
}

// Updated combined MM/YY and CVC field widget
class _CardDateCvcField extends StatelessWidget {
  final TextEditingController expiryMonthController;
  final TextEditingController expiryYearController;
  final TextEditingController cvcController;

  const _CardDateCvcField({
    required this.expiryMonthController,
    required this.expiryYearController,
    required this.cvcController,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48.h,
      decoration: BoxDecoration(
        border: Border.all(color: Color(0xFF23A6B7), width: 1.5.w),
        borderRadius: BorderRadius.circular(22.r),
        color: Colors.white,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: expiryMonthController,
              style: TextStyle(color: Color(0xFF28A9BF)),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'MM',
                hintStyle: TextStyle(color: Color(0xFF28A9BF)),
                contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
            ),
          ),
          Text('/', style: TextStyle(color: Color(0xFF28A9BF), fontSize: 16.sp)),
          Expanded(
            child: TextField(
              controller: expiryYearController,
              style: TextStyle(color: Color(0xFF28A9BF)),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'YY',
                hintStyle: TextStyle(color: Color(0xFF28A9BF)),
                contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
            ),
          ),
          Container(
            width: 1.w,
            height: 28.h,
            color: Colors.black12,
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: cvcController,
                    style: TextStyle(color: Color(0xFF28A9BF)),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: 'CVC',
                      hintStyle: TextStyle(color: Color(0xFF28A9BF)),
                      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(right: 12.w),
                  child: Icon(Icons.account_balance_wallet_outlined, color: Color(0xFFE86B2A), size: 28.sp),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
