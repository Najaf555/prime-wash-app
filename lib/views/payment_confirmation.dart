import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/payment_service.dart';
import 'payment_status.dart';


/// PaymentConfirmationView handles both one-time services and subscription services.
/// 
/// One-time services (e.g., Interior Deep Cleaning, In & Out Wash, Exterior Polishing):
/// - Create Stripe Payment Intent (one-time charge)
/// - Save transaction to Firestore
/// - Create booking document
/// - Navigate to PaymentStatusView
/// 
/// Subscription services:
/// - Create Stripe Subscription
/// - Save transaction and subscription to Firestore
/// - Create booking document
/// - Navigate to PaymentStatusView

class PaymentConfirmationView extends StatefulWidget {
  final String userId;
  final Map<String, dynamic> paymentData;
  final String? packageName;
  final String? packagePrice;
  final String? packageDescription;
  final List<String>? packageFeatures;
  final String? packageId;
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
  
  const PaymentConfirmationView({
    super.key,
    required this.userId,
    required this.paymentData,
    this.packageName,
    this.packagePrice,
    this.packageDescription,
    this.packageFeatures,
    this.packageId,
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
  State<PaymentConfirmationView> createState() => _PaymentConfirmationViewState();
}

class _PaymentConfirmationViewState extends State<PaymentConfirmationView> {
  bool _isLoading = false;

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
        title: Text('Confirmation', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18.sp)),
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
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 8.h),
              // Stepper
              Center(
                child: SizedBox(
                  width: 325.w,
                  child: Column(
                    children: [
                      SizedBox(
                        height: 20.h,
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
                            _StepperCircle(isFilled: true, isCheck: true, size: 16.r),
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
                            child: Text('Booking details', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11.sp, color: Colors.black54)),
                          ),
                          Expanded(
                            child: Text('Payment methods', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11.sp, color: Colors.black54)),
                          ),
                          Expanded(
                            child: Text('Confirmation', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.sp, color: Colors.black)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 18.h),
              // Man washing image
              Center(
                child: Image.asset(
                  'assets/images/manwashing.png',
                  width: 432.w,
                  height: 288.h,
                  fit: BoxFit.contain,
                ),
              ),
              SizedBox(height: 18.h),
              // Package details
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: Colors.black12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Package Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
                    SizedBox(height: 12.h),
                    


                    _InfoRow(label: 'Package Name', value: widget.packageName ?? 'Custom Booking'),
                    _InfoRow(label: 'Price', value: widget.totalCost != null ? '\$${widget.totalCost!.toStringAsFixed(2)}' : widget.packagePrice ?? '\$50.00'),
                    if (widget.vehicleQuantity != null && widget.vehicleQuantity! > 1) ...[
                      _InfoRow(
                        label: 'Quantity Breakdown', 
                        value: '${widget.vehicleQuantity} vehicles × \$${(widget.totalCost! / widget.vehicleQuantity!).toStringAsFixed(2)} each'
                      ),
                    ],
                    if (widget.packageDescription != null)
                      _InfoRow(label: 'Description', value: widget.packageDescription),
                    if (widget.startDate != null)
                      _InfoRow(label: 'Start Date', value: _formatDate(widget.startDate!)),
                    if (widget.selectedVehicleType != null) ...[
                      _VehicleTypeInfoRow(vehicleTypeId: widget.selectedVehicleType!),
                    ] else ...[
                      _InfoRow(
                        label: 'Vehicle Type',
                        value: 'Not selected',
                        icon: Icons.directions_car,
                      ),
                    ],
                    if (widget.location != null && widget.location!.isNotEmpty)
                      _InfoRow(label: 'Location', value: widget.location),
                    if (widget.autoRenew != null)
                      _InfoRow(label: 'Auto Renew', value: widget.autoRenew! ? 'Yes' : 'No'),
                  ],
                ),
              ),
              SizedBox(height: 16.h),
              // Payment details
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: Colors.black12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Payment Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
                    SizedBox(height: 12.h),
                    _InfoRow(
                      label: 'Payment Method',
                      valueWidget: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            width: 40.w,
                            height: 25.h,
                            child: Image.asset('assets/images/mastercard.png', fit: BoxFit.contain),
                          ),
                        ],
                      ),
                    ),

                    _InfoRow(label: 'Amount', value: widget.totalCost != null ? '\$${widget.totalCost!.toStringAsFixed(2)}' : (widget.paymentData['transactionData']?['amountInDollars'] != null 
                        ? '\$${widget.paymentData['transactionData']['amountInDollars']}' 
                        : widget.packagePrice ?? '\$50.00')),
                    _InfoRow(label: 'Status', value: 'Payment Successful'),
                  ],
                ),
              ),
              SizedBox(height: 24.h),
              // Confirm button
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFFE86B2A),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
                  ),

                  onPressed: _isLoading ? null : () async {
                    // Set loading state
                    setState(() {
                      _isLoading = true;
                    });
                    
                    try {
                    // Save booking details to Firestore
                    await _saveBookingToFirestore(context);
                    
                    // Navigate to payment status

                      if (mounted) {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PaymentStatusView(
                            isAdmin: false,
                          transactionData: widget.paymentData['transactionData'],
                          packageName: widget.packageName,
                          customerName: widget.paymentData['transactionData']?['fullName'],
                          transactionDate: DateTime.now(),
                          totalCost: widget.totalCost != null ? '\$${widget.totalCost!.toStringAsFixed(2)}' : null,
                          ),
                        ),
                      );

                      }
                    } catch (e) {
                      // Reset loading state on error
                      if (mounted) {
                        setState(() {
                          _isLoading = false;
                        });
                      }
                    }
                  },
                  child: _isLoading 
                    ? SizedBox(
                        width: 20.w,
                        height: 20.h,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.w,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text('Confirm', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ),
              SizedBox(height: 18.h),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveBookingToFirestore(BuildContext context) async {
    try {

      print('=== Booking Save Process Started ===');

      if (widget.userId.isEmpty) {
        _showError(context, 'Error: User ID is required');
        return;
      }
      
      // Check if this is a one-time service
      final serviceType = _isOneTimeService() ? 'ONE-TIME SERVICE' : 'SUBSCRIPTION SERVICE';
      print('🔄 Service Type Detection:');
      print('  - Package ID: ${widget.packageId}');
      print('  - Package Name: ${widget.packageName}');
      print('  - Service Type: $serviceType');
      print('  - Contains "_one_time": ${widget.packageId?.contains('_one_time')}');
      
      if (_isOneTimeService()) {
        print('🔄 Processing as ONE-TIME SERVICE: ${widget.packageName}');
        await _processOneTimeService(context);
      } else {
        print('🔄 Processing as SUBSCRIPTION SERVICE: ${widget.packageName}');
        await _processSubscriptionService(context);
      }
      
    } catch (e) {
      print('Error in _saveBookingToFirestore: $e');
      _showError(context, 'Something went wrong. Please try again.');
    }
  }

     /// Process one-time service payment
   /// This method creates the one-time service booking and updates the user document
   /// The "My Services" section will appear after this method completes successfully
   Future<void> _processOneTimeService(BuildContext context) async {
    try {
      print('=== One-Time Service Payment Process Started ===');
      
      // Validate that this is indeed a one-time service
      if (!_isOneTimeService()) {
        print('❌ Error: Attempted to process subscription service as one-time service');
        _showError(context, 'Invalid service type. Please try again.');
            return;
          }
          

      String stripeCustomerId = '';
      String stripePaymentIntentId = '';

      // -------------------------------
      // 1. Create Stripe Customer (if doesn't exist)
      // -------------------------------
      print('Step 1: Creating Stripe customer...');
      print('Customer email: ${widget.paymentData['transactionData']?['email']}');
      print('Customer name: ${widget.paymentData['transactionData']?['fullName']}');
      
          final customerResult = await PaymentService.createStripeCustomer(

        email: widget.paymentData['transactionData']?['email'] ?? 'user@example.com',
        fullName: widget.paymentData['transactionData']?['fullName'] ?? 'User',
        userId: widget.userId,
          );

          if (!customerResult['success']) {

        print('❌ Customer creation failed: ${customerResult['error']}');
        _showError(context, 'Customer creation failed: ${customerResult['error']}');
            return;
          }
      stripeCustomerId = customerResult['customer_id'];
      print('✅ Customer created successfully: $stripeCustomerId');

             // -------------------------------
       // 2. Process Payment (one-time payment)
       // -------------------------------
       print('Step 2: Processing payment...');
       print('Amount: ${widget.paymentData['transactionData']?['amount']} cents');
       print('Package: ${widget.packageName}');
       
       final paymentResult = await PaymentService.processPayment(
         fullName: widget.paymentData['transactionData']?['fullName'] ?? 'User',
         email: widget.paymentData['transactionData']?['email'] ?? 'user@example.com',
         cardNumber: widget.paymentData['transactionData']?['cardNumber'] ?? '4242424242424242',
         expiryMonth: widget.paymentData['transactionData']?['expiryMonth'] ?? '12',
         expiryYear: widget.paymentData['transactionData']?['expiryYear'] ?? '2025',
         cvc: widget.paymentData['transactionData']?['cvc'] ?? '123',
         zipCode: widget.paymentData['transactionData']?['zipCode'] ?? '12345',
         userId: widget.userId,
         packageName: widget.packageName ?? 'One-time Service',
         packagePrice: widget.packagePrice ?? '\$50.00',
         packageDescription: widget.packageDescription ?? 'One-time car wash service',
         packageFeatures: widget.packageFeatures ?? ['Service'],
         packageId: widget.packageId,
         startDate: widget.startDate,
         endDate: widget.endDate,
         selectedDay: widget.selectedDay,
         selectedDays: widget.selectedDays,
         selectedTime: widget.selectedTime,
         location: widget.location,
         autoRenew: false, // Always false for one-time services
       );

       if (!paymentResult['success']) {
         print('❌ Payment processing failed: ${paymentResult['error']}');
         _showError(context, 'Payment processing failed: ${paymentResult['error']}');
         return;
       }
       
       // Extract payment intent ID from transaction data
       final transactionData = paymentResult['transactionData'] as Map<String, dynamic>?;
       if (transactionData == null) {
         print('❌ No transaction data returned from payment processing');
         _showError(context, 'Payment processing completed but no transaction data received');
            return;
          }


       stripePaymentIntentId = transactionData['paymentIntentId'] ?? '';
       print('✅ Payment processed successfully! Payment Intent ID: $stripePaymentIntentId');

                    // -------------------------------
       // 3. Save Firestore Documents
       // -------------------------------
       print('Step 3: Saving booking to Firestore...');

      // Get vehicle type name if vehicle type is selected
      String? vehicleTypeName;
      if (widget.selectedVehicleType != null) {
        try {
          final vehicleTypeDoc = await FirebaseFirestore.instance
              .collection('vehicle_types')
              .doc(widget.selectedVehicleType)
              .get();
          
          if (vehicleTypeDoc.exists) {
            final vehicleTypeData = vehicleTypeDoc.data() as Map<String, dynamic>?;
            vehicleTypeName = vehicleTypeData?['name'] ?? 'Unknown Vehicle Type';
            print('✅ Vehicle type name fetched: $vehicleTypeName');
          } else {
            vehicleTypeName = 'Vehicle Type Not Found';
            print('⚠️ Vehicle type document not found, using fallback name');
          }
        } catch (e) {
          vehicleTypeName = 'Error Loading Vehicle Type';
          print('❌ Error fetching vehicle type name: $e');
        }
      }

      final bookingRef = FirebaseFirestore.instance.collection('bookings').doc();
      print('Creating booking document: ${bookingRef.id}');
      
      await bookingRef.set({
        'autoRenew': false, // Always false for one-time services
        'bookingId': bookingRef.id,
        'cleaner_id': null, // Will be assigned by Cloud Function
        'cleaningTimeSlot': widget.selectedTimeSlot, // Complete time slot data
        'id': bookingRef.id, // Use 'id' field as per structure
        'isActive': true, // Mark as active
        'createdAt': FieldValue.serverTimestamp(),
        'customerEmail': widget.paymentData['transactionData']?['email'] ?? 'user@example.com',
        'customerName': widget.paymentData['transactionData']?['fullName'] ?? 'User',
        'location': widget.location,
        'locationData': widget.locationData, // Complete location data as map
        'selectedDate': widget.startDate, // Use startDate as selectedDate
        'packageFeatures': widget.packageFeatures ?? ['One-time Service'],
        'packageId': widget.packageId,
        'packageName': widget.packageName ?? 'One-time Service',
        'packagePrice': widget.packagePrice ?? '\$50.00',
        'status': 'scheduled', // scheduled | completed | skipped | rescheduled
        'stripeCustomerId': stripeCustomerId,
        'stripeSubscriptionId': stripePaymentIntentId, // Use payment intent ID for one-time
        'subscriptionId': null, // null for one-time services
        'transactionId': transactionData['transactionId'],
        'updatedAt': FieldValue.serverTimestamp(),
        'userId': widget.userId,
        'vehicleType': widget.selectedVehicleType, // Vehicle type document ID
        'vehicleTypeName': vehicleTypeName, // Vehicle type actual name
        'wash_days': widget.selectedDayNames ?? [], // Day names array
        'pre_condition_img': [], // Empty array initially
        'post_condition_img': [], // Empty array initially
      });

             // Update user info with one-time service details - NO subscription fields for one-time services
       await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
         'hasActiveBooking': true,
         'currentBookingId': bookingRef.id,
         'lastBookingDate': FieldValue.serverTimestamp(),
         'stripeCustomerId': stripeCustomerId,
         'serviceType': 'one_time', // Mark as one-time service
         'updatedAt': FieldValue.serverTimestamp(),
       });

             print('✅ All documents created successfully!');
       print('  - Booking ID: ${bookingRef.id}');
       print('  - Transaction ID: ${transactionData['transactionId']}');
       print('  - Stripe Payment Intent ID: $stripePaymentIntentId');
       print('  - Stripe Customer ID: $stripeCustomerId');
       print('  - Service Type: One-time Service');
       print('  - Service Name: ${widget.packageName}');
       
       _showSuccess(context, 'One-time service "${widget.packageName}" booked successfully!');

      print('=== One-Time Service Payment Process Completed ===');
      
             // Navigate to payment status for one-time service
       if (mounted) {
         Navigator.pushReplacement(
           context,
           MaterialPageRoute(
             builder: (context) => PaymentStatusView(
               isAdmin: false,
               transactionData: {
                 ...widget.paymentData['transactionData'],
                 'transactionId': transactionData['transactionId'],
                 'stripePaymentIntentId': stripePaymentIntentId,
                 'amountInDollars': (widget.paymentData['transactionData']?['amount'] ?? 5000) / 100,
                 'packageName': widget.packageName,
                 'serviceType': 'one_time',
               },
               packageName: widget.packageName,
               customerName: widget.paymentData['transactionData']?['fullName'],
               transactionDate: DateTime.now(),
               totalCost: widget.totalCost != null ? '\$${widget.totalCost!.toStringAsFixed(2)}' : null,
             ),
                ),
              );
            }
            

    } catch (e) {
      print('❌ Error in _processOneTimeService: $e');
      _showError(context, 'Failed to process one-time service payment: $e');
      rethrow;
    }
  }

  /// Check if the current service is a one-time service
  bool _isOneTimeService() {
    return widget.packageId?.contains('_one_time') ?? false;
  }

     /// Process subscription service payment
   /// This method activates the PENDING subscription and updates the user document
   /// The "My Services" section will appear after this method completes successfully
   Future<void> _processSubscriptionService(BuildContext context) async {
    try {
      print('=== Subscription Service Payment Process Started ===');
      
      // Validate that this is indeed a subscription service
      if (_isOneTimeService()) {
        print('❌ Error: Attempted to process one-time service as subscription service');
        _showError(context, 'Invalid service type. Please try again.');
        return;
      }
      
             String stripeSubscriptionId = '';
       String stripeCustomerId = '';
       DocumentReference? subscriptionRef; // Will be used in fallback case

      try {
        print('Step 1: Creating Stripe customer...');
        print('Customer email: ${widget.paymentData['transactionData']?['email']}');
        print('Customer name: ${widget.paymentData['transactionData']?['fullName']}');
        
        // Create customer
          final customerResult = await PaymentService.createStripeCustomer(
          email: widget.paymentData['transactionData']?['email'] ?? 'user@example.com',
          fullName: widget.paymentData['transactionData']?['fullName'] ?? 'User',
          userId: widget.userId,
          );

          if (!customerResult['success']) {
          print('❌ Customer creation failed: ${customerResult['error']}');
          _showError(context, 'Customer creation failed: ${customerResult['error']}');
          return;
        }
        stripeCustomerId = customerResult['customer_id'];
        print('✅ Customer created successfully: $stripeCustomerId');

        print('Step 2: Creating payment method...');
        // Create payment method
        final paymentMethodId = await _createNewPaymentMethod();
        if (paymentMethodId.isEmpty) {
          print('❌ Failed to create payment method for subscription');
          _showError(context, 'Failed to create payment method for subscription');
            return;
          }
        print('✅ Payment method created successfully: $paymentMethodId');

        print('Step 3: Creating Stripe subscription...');
        print('Amount: ${widget.paymentData['transactionData']?['amount']} cents');
        print('Package: ${widget.packageName}');
        print('Auto renew: ${widget.autoRenew}');
        
        // Create active subscription
          final stripeResult = await PaymentService.createActiveSubscription(
          customerId: stripeCustomerId,
            paymentMethodId: paymentMethodId,
          amount: widget.paymentData['transactionData']?['amount'] ?? 5000,
          packageName: widget.packageName ?? 'Custom Booking',
          userId: widget.userId,
          autoRenew: widget.autoRenew ?? false,
          customerName: widget.paymentData['transactionData']?['fullName'] ?? 'Customer',
        );

        if (!stripeResult['success']) {
          print('❌ Subscription creation failed: ${stripeResult['error']}');
          _showError(context, 'Subscription creation failed: ${stripeResult['error']}');
          return;
        }

            stripeSubscriptionId = stripeResult['subscription_id'] ?? '';
        print('✅ Stripe Subscription Created: $stripeSubscriptionId');
      } catch (e) {
        print('❌ Stripe subscription error: $e');
        _showError(context, 'Stripe subscription failed. Please try again.');
        return;
      }

      // -------------------------------
      // 2. Save Transaction (ONLY ONCE)
      // -------------------------------
      print('Step 4: Saving transaction to Firestore...');
      print('Transaction data:');
      print('  - User ID: ${widget.userId}');
      print('  - Package: ${widget.packageName}');
      print('  - Amount: ${widget.paymentData['transactionData']?['amount']} cents');
      print('  - Customer: ${widget.paymentData['transactionData']?['fullName']}');
      print('  - Email: ${widget.paymentData['transactionData']?['email']}');
      
      final transactionData = await PaymentService.saveTransactionToFirestore(
        userId: widget.userId,
        paymentIntentId: widget.paymentData['transactionData']?['paymentIntentId'] ?? '',
        packageName: widget.packageName ?? 'Custom Booking',
        packagePrice: widget.packagePrice ?? '\$50.00',
        packageDescription: widget.packageDescription ?? 'Custom car wash booking',
        packageFeatures: widget.packageFeatures ?? ['Custom Service'],
        packageId: widget.packageId,
        amount: widget.paymentData['transactionData']?['amount'] ?? 5000,
        fullName: widget.paymentData['transactionData']?['fullName'] ?? 'User',
        email: widget.paymentData['transactionData']?['email'] ?? 'user@example.com',
        cardLast4: widget.paymentData['transactionData']?['cardLast4'] ?? '0000',
        startDate: widget.startDate,
        endDate: widget.endDate,
        selectedDay: widget.selectedDay,
        selectedDays: widget.selectedDays,
        selectedTime: widget.selectedTime,
        selectedTimeSlot: widget.selectedTimeSlot, // ✅ ADDED: Time slot data
        location: widget.location,
        autoRenew: widget.autoRenew,
      );
      
      if (transactionData['transactionId'] == null) {
        print('❌ Failed to save transaction: ${transactionData['error']}');
        _showError(context, 'Failed to save transaction: ${transactionData['error']}');
        return;
      }
      
      print('✅ Transaction saved successfully: ${transactionData['transactionId']}');
          
              // -------------------------------
        // 3. Save Firestore Documents
        // -------------------------------
        print('Step 5: Saving booking & subscription to Firestore...');

      // Get vehicle type name if vehicle type is selected
      String? vehicleTypeName;
      if (widget.selectedVehicleType != null) {
        try {
          final vehicleTypeDoc = await FirebaseFirestore.instance
              .collection('vehicle_types')
              .doc(widget.selectedVehicleType)
              .get();
          
          if (vehicleTypeDoc.exists) {
            final vehicleTypeData = vehicleTypeDoc.data() as Map<String, dynamic>?;
            vehicleTypeName = vehicleTypeData?['name'] ?? 'Unknown Vehicle Type';
            print('✅ Vehicle type name fetched: $vehicleTypeName');
                } else {
            vehicleTypeName = 'Vehicle Type Not Found';
            print('⚠️ Vehicle type document not found, using fallback name');
          }
        } catch (e) {
          vehicleTypeName = 'Error Loading Vehicle Type';
          print('❌ Error fetching vehicle type name: $e');
        }
      }
      
      // No booking document creation for subscription services - only subscription documents

      // Find and update the existing PENDING subscription document
      print('Step 5a: Finding and updating existing PENDING subscription...');
      print('🔍 Searching for pending subscription with:');
      print('  - User ID: ${widget.userId}');
      print('  - Package ID: ${widget.packageId}');
      print('  - Status: pending');
      
      final pendingSubscriptionsQuery = await FirebaseFirestore.instance
          .collection('subscriptions')
          .where('userId', isEqualTo: widget.userId)
          .where('packageId', isEqualTo: widget.packageId)
          .where('status', isEqualTo: 'pending')
          .limit(1)
          .get();
      
      print('🔍 Pending subscription query results:');
      print('  - Documents found: ${pendingSubscriptionsQuery.docs.length}');
      if (pendingSubscriptionsQuery.docs.isNotEmpty) {
        print('  - First document ID: ${pendingSubscriptionsQuery.docs.first.id}');
      }

      if (pendingSubscriptionsQuery.docs.isNotEmpty) {
        final pendingSubscriptionDoc = pendingSubscriptionsQuery.docs.first;
        final pendingSubscriptionId = pendingSubscriptionDoc.id;
        
        print('✅ Found pending subscription: $pendingSubscriptionId');
        
        // Update the pending subscription with Stripe and payment information following exact structure
        await pendingSubscriptionDoc.reference.update({
          'id': pendingSubscriptionId, // Use 'id' field as per structure
          'autoRenew': widget.autoRenew ?? false,
          'cleaningTimeSlot': widget.selectedTimeSlot, // Complete time slot data
          'isActive': true, // Mark as active
          'createdAt': FieldValue.serverTimestamp(),
          'customerEmail': widget.paymentData['transactionData']?['email'] ?? 'user@example.com',
          'customerName': widget.paymentData['transactionData']?['fullName'] ?? 'User',
          'location': widget.location,
          'locationData': widget.locationData, // Complete location data as map
          'packageDescription': widget.packageDescription ?? 'Custom car wash booking',
          'packageFeatures': widget.packageFeatures ?? ['Custom Service'],
          'packageId': widget.packageId,
          'packageName': widget.packageName ?? 'Custom Package',
          'packagePrice': widget.packagePrice ?? '\$50.00',
          'selectedDays': widget.selectedDays ?? [],
          'startDate': widget.startDate,
          'status': 'pending', // Start as pending as per structure
          'stripeCustomerId': stripeCustomerId,
          'stripeSubscriptionId': stripeSubscriptionId,
          'subscriptionId': pendingSubscriptionId, // Firebase subscription document ID
        'transactionId': transactionData['transactionId'],
          'updatedAt': FieldValue.serverTimestamp(),
          'userId': widget.userId,
          'vehicleType': widget.selectedVehicleType, // Vehicle type document ID
          'vehicleTypeName': vehicleTypeName, // Vehicle type actual name
          'wash_days': widget.selectedDayNames ?? [], // Day names array
        });
        
                 print('✅ Pending subscription activated: $pendingSubscriptionId');
         print('🎯 "My Services" section will now display: ${widget.packageName}');
             } else {
         print('⚠️  No pending subscription found, creating new one...');
         
         // Fallback: create new subscription document if pending one not found
         subscriptionRef = FirebaseFirestore.instance.collection('subscriptions').doc();
        print('Creating new subscription document: ${subscriptionRef.id}');
        await subscriptionRef.set({
          'id': subscriptionRef.id, // Use 'id' field as per structure
          'autoRenew': widget.autoRenew ?? false,
          'cleaningTimeSlot': widget.selectedTimeSlot, // Complete time slot data
          'isActive': true, // Mark as active
        'createdAt': FieldValue.serverTimestamp(),
          'customerEmail': widget.paymentData['transactionData']?['email'] ?? 'user@example.com',
          'customerName': widget.paymentData['transactionData']?['fullName'] ?? 'User',
          'location': widget.location,
          'locationData': widget.locationData, // Complete location data as map
          'packageDescription': widget.packageDescription ?? 'Custom car wash booking',
          'packageFeatures': widget.packageFeatures ?? ['Custom Service'],
          'packageId': widget.packageId,
          'packageName': widget.packageName ?? 'Custom Booking',
          'packagePrice': widget.packagePrice ?? '\$50.00',
          'selectedDays': widget.selectedDays ?? [],
          'startDate': widget.startDate,
          'status': 'pending', // Start as pending as per structure
          'stripeCustomerId': stripeCustomerId,
          'stripeSubscriptionId': stripeSubscriptionId,
          'subscriptionId': subscriptionRef.id, // Firebase subscription document ID
          'transactionId': transactionData['transactionId'],
        'updatedAt': FieldValue.serverTimestamp(),
          'userId': widget.userId,
          'vehicleType': widget.selectedVehicleType, // Vehicle type document ID
          'vehicleTypeName': vehicleTypeName, // Vehicle type actual name
          'wash_days': widget.selectedDayNames ?? [], // Day names array
        });
        
        print('✅ New subscription created: ${subscriptionRef.id}');
        print('📝 Subscription reference details:');
        print('  - Reference path: ${subscriptionRef.path}');
        print('  - Document ID: ${subscriptionRef.id}');
        print('  - Is null: ${subscriptionRef == null}');
      }

      // Get subscription ID for user document update
      String subscriptionIdToUse = 'unknown';
      
      if (pendingSubscriptionsQuery.docs.isNotEmpty) {
        subscriptionIdToUse = pendingSubscriptionsQuery.docs.first.id;
        print('✅ Using existing pending subscription ID: $subscriptionIdToUse');
      } else if (subscriptionRef != null) {
        subscriptionIdToUse = subscriptionRef.id;
        print('✅ Using newly created subscription ID: $subscriptionIdToUse');
      } else {
        print('⚠️ Warning: No subscription ID available for user update');
      }

             // Update transaction with subscription info
       await FirebaseFirestore.instance
           .collection('transactions')
           .doc(transactionData['transactionId'])
           .update({
         'stripeSubscriptionId': stripeSubscriptionId,
         'stripeCustomerId': stripeCustomerId,
         'subscriptionId': subscriptionIdToUse,
         'hasSubscription': true,
         'updatedAt': FieldValue.serverTimestamp(),
       });

             // Update user info with subscription details only - no booking references
       await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
         'stripeCustomerId': stripeCustomerId,
         'hasActiveSubscription': true,
         'subscriptionId': subscriptionIdToUse,
         'subscriptionStatus': 'active',
         'activePackageName': widget.packageName ?? 'Custom Package',
         'activePackageId': widget.packageId,
         'serviceType': 'subscription', // Mark as subscription service
         'lastSubscriptionDate': FieldValue.serverTimestamp(), // Track subscription date
        'updatedAt': FieldValue.serverTimestamp(),
      });


             print('✅ All subscription documents created successfully!');
       print('  - Subscription ID: $subscriptionIdToUse');
       print('  - Transaction ID: ${transactionData['transactionId']}');
       print('  - Stripe Subscription ID: $stripeSubscriptionId');
       print('  - Stripe Customer ID: $stripeCustomerId');
       print('  - Service Type: Subscription Service');
      
      _showSuccess(context, 'Subscription "${widget.packageName}" created successfully!');

      print('=== Subscription Service Payment Process Completed ===');
    } catch (e) {

      print('Error in _saveBookingToFirestore: $e');
      _showError(context, 'Something went wrong. Please try again.');
    }
  }

  void _showError(BuildContext context, String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    }
  }

  void _showSuccess(BuildContext context, String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.green),
      );
    }
  }

  Future<String> _createNewPaymentMethod() async {

    try {
      // Get the actual card details from the payment method view
      final cardNumber = widget.paymentData['transactionData']?['cardNumber'] ?? '4242424242424242';
      final expiryMonth = widget.paymentData['transactionData']?['expiryMonth'] ?? '12';
      final expiryYear = widget.paymentData['transactionData']?['expiryYear'] ?? '2025';
      final cvc = widget.paymentData['transactionData']?['cvc'] ?? '123';
      final fullName = widget.paymentData['transactionData']?['fullName'] ?? 'User';
      
      print('Creating payment method with card: ${cardNumber.substring(0, 4)}****${cardNumber.substring(cardNumber.length - 4)}');
      print('Card details: $expiryMonth/$expiryYear, CVC: $cvc, Name: $fullName');
      
      // Validate that we have the required card details
      if (cardNumber.isEmpty || expiryMonth.isEmpty || expiryYear.isEmpty || cvc.isEmpty) {
        print('❌ Missing card details for payment method creation');
        return '';
      }
    
    final newPaymentMethodResult = await PaymentService.createPaymentMethod(
      cardNumber: cardNumber,

        expiryMonth: expiryMonth,
        expiryYear: expiryYear,
        cvc: cvc,
        billingDetails: fullName,
    );
    
    if (!newPaymentMethodResult['success']) {

        print('❌ Failed to create new payment method for subscription: ${newPaymentMethodResult['error']}');
      return '';
    }
    
    final paymentMethodId = newPaymentMethodResult['payment_method_id'];

      print('✅ Created new payment method ID for Stripe subscription: $paymentMethodId');
    return paymentMethodId;

    } catch (e) {
      print('❌ Error creating payment method: $e');
      return '';
    }
  }

  String _formatDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 
                   'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final month = months[date.month - 1];
    final day = date.day.toString().padLeft(2, '0');
    final year = date.year.toString();
    
    return '$day $month $year';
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
          ? const Icon(Icons.check, color: Colors.white, size: 12)
          : null,
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? valueWidget;
  final IconData? icon;
  final TextStyle? valueStyle;
  final TextStyle? labelStyle;
  
  const _InfoRow({
    required this.label, 
    this.value, 
    this.valueWidget,
    this.icon,
    this.valueStyle,
    this.labelStyle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16.sp, color: Colors.black38),
            SizedBox(width: 4.w),
          ],
          Expanded(
            child: Text('• $label', style: labelStyle ?? TextStyle(color: Colors.black54, fontSize: 14.sp)),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: valueWidget ??
                (value != null
                    ? Text(
                        value!,
                        style: valueStyle ?? TextStyle(color: Colors.black, fontSize: 14.sp),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                      )
                    : const SizedBox()),
          ),
        ],
      ),
    );
  }
}

class _VehicleTypeInfoRow extends StatelessWidget {
  final String vehicleTypeId;
  
  const _VehicleTypeInfoRow({required this.vehicleTypeId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance
          .collection('vehicle_types')
          .doc(vehicleTypeId)
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _InfoRow(
            label: 'Vehicle Type',
            value: 'Loading...',
            icon: Icons.directions_car,
          );
        }
        
        if (snapshot.hasError || !snapshot.data!.exists) {
          return _InfoRow(
            label: 'Vehicle Type',
            value: 'Vehicle type not found',
            icon: Icons.directions_car,
          );
        }
        
        final vehicleTypeData = snapshot.data!.data() as Map<String, dynamic>?;
        final vehicleTypeName = vehicleTypeData?['name'] ?? 'Unknown Vehicle Type';
        
        return _InfoRow(
          label: 'Vehicle Type',
          value: vehicleTypeName,
          icon: Icons.directions_car,
        );
      },
    );
  }
}










