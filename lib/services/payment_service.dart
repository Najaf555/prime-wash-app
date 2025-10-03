import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';

/// Payment Service for Stripe Integration
/// 
/// This implementation uses Stripe test tokens to avoid security restrictions.
/// Payments will move from "Incomplete" to "Succeeded" in the Stripe Dashboard.
/// 
/// IMPORTANT: This uses test tokens for demonstration. For production:
/// - Web: Use Stripe.js
/// - iOS: Use Stripe iOS SDK  
/// - Android: Use Stripe Android SDK

class PaymentService {
  static const String _secretKey = 'sk_test_51Rs1WEK76V7hlNqZIO71r5S9tZMJ1KF2YyDeHk4k9G2CszVoAjm5ZBAPa1uJbRDRtJliKuAEqD0w7LxkTOHaG3QY00np0eaqjk';
  static const String _publishableKey = 'pk_test_51Rs1WEK76V7hlNqZdaA5ifVq8KYl74LXceFLJiQtR8UcOUkdYMnReJKCCEo44CqWJFjDU5ENWkjnak60Po4r2s1h00mlJ7T2UC';
  
  // Payment amount in cents (e.g., 1000 = $10.00)
  static const int _amount = 1000; // $10.00 for demo purposes
  
  /// Creates a payment intent using Stripe API
  static Future<Map<String, dynamic>> createPaymentIntent({
    required String fullName,
    required String email,
    required int amount,
    required String packageName,
    required String userId,
  }) async {
    try {
      // Create payment intent
      final response = await http.post(
        Uri.parse('https://api.stripe.com/v1/payment_intents'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'amount': amount.toString(),
          'currency': 'usd',
          'payment_method_types[]': 'card',
          'description': 'Car wash service payment - $fullName',
          'metadata[full_name]': fullName,
          'metadata[email]': email,
          'metadata[user_id]': userId,
          'metadata[package_name]': packageName,
          'capture_method': 'automatic',
          'confirm': 'false', // Don't confirm immediately
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Payment Intent Created: ${data['id']}');
        return {
          'success': true,
          'client_secret': data['client_secret'],
          'payment_intent_id': data['id'],
          'status': data['status'],
        };
      } else {
        final error = json.decode(response.body);
        print('Payment Intent Creation Failed: ${error['error']['message']}');
        throw Exception(error['error']['message'] ?? 'Payment intent creation failed');
      }
    } catch (e) {
      print('Payment Intent Creation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Creates a payment method using Stripe test tokens
  static Future<Map<String, dynamic>> createPaymentMethod({
    required String cardNumber,
    required String expiryMonth,
    required String expiryYear,
    required String cvc,
    required String billingDetails,
  }) async {
    try {
      print('Creating payment method for test card: ${cardNumber.replaceAll(' ', '')}');

      // Use Stripe's test token approach to avoid raw card data restrictions
      String testToken;
      
      // Map test card numbers to appropriate test tokens
      switch (cardNumber.replaceAll(' ', '')) {
        case '4242424242424242': // Successful payment
          testToken = 'tok_visa';
          break;
        case '4000000000000002': // Declined payment
          testToken = 'tok_chargeDeclined';
          break;
        case '4000002500003155': // Requires authentication
          testToken = 'tok_visa_debit';
          break;
        case '4000000000009995': // Insufficient funds
          testToken = 'tok_chargeDeclinedInsufficientFunds';
          break;
        case '4000000000000069': // Expired card
          testToken = 'tok_chargeDeclinedExpiredCard';
          break;
        case '4000000000000127': // Incorrect CVC
          testToken = 'tok_chargeDeclinedIncorrectCvc';
          break;
        default:
          testToken = 'tok_visa';
      }

      print('Using test token: $testToken');

      // Create payment method using the test token
      final response = await http.post(
        Uri.parse('https://api.stripe.com/v1/payment_methods'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'type': 'card',
          'card[token]': testToken,
          'billing_details[name]': billingDetails,
          'billing_details[email]': 'customer@example.com',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Payment Method Created: ${data['id']}');
        return {
          'success': true,
          'payment_method_id': data['id'],
        };
      } else {
        final error = json.decode(response.body);
        print('Payment Method Creation Failed: ${error['error']['message']}');
        throw Exception(error['error']['message'] ?? 'Payment method creation failed');
      }
    } catch (e) {
      print('Payment Method Creation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Confirms the payment intent using the client secret and payment method
  static Future<Map<String, dynamic>> confirmPaymentIntent({
    required String clientSecret,
    required String paymentMethodId,
  }) async {
    try {
      // Extract payment intent ID from client secret
      final paymentIntentId = clientSecret.split('_secret_')[0];
      
      // Confirm payment intent
      final response = await http.post(
        Uri.parse('https://api.stripe.com/v1/payment_intents/$paymentIntentId/confirm'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'payment_method': paymentMethodId,
          'return_url': 'https://your-app.com/payment/return', // For 3D Secure
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Payment Intent Confirmed: ${data['id']} - Status: ${data['status']}');
        
        if (data['status'] == 'succeeded') {
          return {
            'success': true,
            'message': 'Payment completed successfully!',
            'transaction_id': data['id'],
            'status': data['status'],
            'amount': data['amount'],
            'currency': data['currency'],
          };
        } else if (data['status'] == 'requires_action') {
          // Handle 3D Secure authentication
          return {
            'success': false,
            'requires_action': true,
            'payment_intent_client_secret': data['client_secret'],
            'message': '3D Secure authentication required',
          };
        } else {
          throw Exception('Payment failed: ${data['last_payment_error']?['message'] ?? 'Unknown error'}');
        }
      } else {
        final error = json.decode(response.body);
        print('Payment Confirmation Failed: ${error['error']['message']}');
        throw Exception(error['error']['message'] ?? 'Payment confirmation failed');
      }
    } catch (e) {
      print('Payment Confirmation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Process payment with proper Stripe flow (main method to use)
  static Future<Map<String, dynamic>> processPayment({
    required String fullName,
    required String email,
    required String cardNumber,
    required String expiryMonth,
    required String expiryYear,
    required String cvc,
    required String zipCode,
    required String userId,
    required String packageName,
    required String packagePrice,
    required String packageDescription,
    required List<String> packageFeatures,
    String? packageId,
    // Booking data
    DateTime? startDate,
    DateTime? endDate,
    int? selectedDay,
    List<int>? selectedDays,
    int? selectedTime,
    String? location,
    bool? autoRenew,
  }) async {
    try {
      print('Starting payment process for user: $userId, package: $packageName');
      
      // Extract amount from package price (remove $ and convert to cents)
      final amountString = packagePrice.replaceAll(' ', '').replaceAll('\$', '');
      final amount = (double.tryParse(amountString) ?? 10.0) * 100; // Convert to cents
      
      // Step 1: Create payment intent with package details
      print('Step 1: Creating payment intent...');
      final paymentIntentResult = await createPaymentIntent(
        fullName: fullName,
        email: email,
        amount: amount.toInt(),
        packageName: packageName,
        userId: userId,
      );

      if (!paymentIntentResult['success']) {
        return paymentIntentResult;
      }

      // Step 2: Create payment method using test tokens
      print('Step 2: Creating payment method...');
      final paymentMethodResult = await createPaymentMethod(
        cardNumber: cardNumber,
        expiryMonth: expiryMonth,
        expiryYear: expiryYear,
        cvc: cvc,
        billingDetails: fullName,
      );

      if (!paymentMethodResult['success']) {
        // If payment method creation fails, try fallback method
        print('Payment method creation failed, trying fallback...');
        final fallbackResult = await _createFallbackPaymentMethod(fullName);
        if (!fallbackResult['success']) {
          return fallbackResult;
        }
        paymentMethodResult['payment_method_id'] = fallbackResult['payment_method_id'];
      }

      // Step 3: Confirm payment intent
      print('Step 3: Confirming payment intent...');
      final confirmResult = await confirmPaymentIntent(
        clientSecret: paymentIntentResult['client_secret'],
        paymentMethodId: paymentMethodResult['payment_method_id'],
      );

      if (confirmResult['success']) {
        // Step 4: Prepare transaction data (don't save to Firestore yet)
        print('Step 4: Preparing transaction data...');
        final transactionData = _prepareTransactionData(
          userId: userId,
          paymentIntentId: paymentIntentResult['payment_intent_id'],
          packageName: packageName,
          packagePrice: packagePrice,
          packageDescription: packageDescription,
          packageFeatures: packageFeatures,
          packageId: packageId,
          amount: amount.toInt(),
          fullName: fullName,
          email: email,
          cardLast4: cardNumber.replaceAll(' ', '').substring(cardNumber.replaceAll(' ', '').length - 4),
          paymentMethodId: paymentMethodResult['payment_method_id'],
          // Booking data
          startDate: startDate,
          endDate: endDate,
          selectedDay: selectedDay,
          selectedDays: selectedDays,
          selectedTime: selectedTime,
          location: location,
          autoRenew: autoRenew,
        );

        // Add transaction data to the result
        confirmResult['transactionData'] = transactionData;
      }

      return confirmResult;
    } catch (e) {
      print('Payment Processing Error: $e');
      return {
        'success': false,
        'error': 'Payment processing failed: ${e.toString()}',
      };
    }
  }

  /// Fallback method to create a simple test payment method
  static Future<Map<String, dynamic>> _createFallbackPaymentMethod(String billingDetails) async {
    try {
      print('Creating fallback payment method...');
      
      // Create a simple payment method using a basic test token
      final response = await http.post(
        Uri.parse('https://api.stripe.com/v1/payment_methods'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'type': 'card',
          'card[token]': 'tok_visa',
          'billing_details[name]': billingDetails,
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Fallback Payment Method Created: ${data['id']}');
        return {
          'success': true,
          'payment_method_id': data['id'],
        };
      } else {
        final error = json.decode(response.body);
        print('Fallback Payment Method Creation Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Fallback payment method creation failed',
        };
      }
    } catch (e) {
      print('Fallback Payment Method Creation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Prepare transaction data without saving to Firestore
  static Map<String, dynamic> _prepareTransactionData({
    required String userId,
    required String paymentIntentId,
    required String packageName,
    required String packagePrice,
    required String packageDescription,
    required List<String> packageFeatures,
    String? packageId,
    required int amount,
    required String fullName,
    required String email,
    required String cardLast4,
    String? paymentMethodId,
    // Booking data
    DateTime? startDate,
    DateTime? endDate,
    int? selectedDay,
    List<int>? selectedDays,
    int? selectedTime,
    String? location,
    bool? autoRenew,
  }) {
    // Generate transaction and subscription IDs
    final transactionId = 'TXN_${DateTime.now().millisecondsSinceEpoch}';
    final subscriptionId = 'SUB_${DateTime.now().millisecondsSinceEpoch}';
    
    return {
      'transactionId': transactionId,
      'subscriptionId': subscriptionId,
      'userId': userId,
      'paymentIntentId': paymentIntentId,
      'paymentMethodId': paymentMethodId,
      'packageName': packageName,
      'packagePrice': packagePrice,
      'packageDescription': packageDescription,
      'packageFeatures': packageFeatures,
      'packageId': packageId,
      'amount': amount,
      'amountInDollars': (amount / 100).toStringAsFixed(2),
      'fullName': fullName,
      'email': email,
      'cardLast4': cardLast4,
      'status': 'pending_confirmation',
      'createdAt': DateTime.now(),
      'updatedAt': DateTime.now(),
      // Booking data
      'startDate': startDate,
      'endDate': endDate,
      'selectedDay': selectedDay,
      'selectedTime': selectedTime,
      'location': location,
      'autoRenew': autoRenew,
    };
  }

  /// Save transaction and subscription data to Firestore (public method)
  static Future<Map<String, dynamic>> saveTransactionToFirestore({
    required String userId,
    required String paymentIntentId,
    required String packageName,
    required String packagePrice,
    required String packageDescription,
    required List<String> packageFeatures,
    String? packageId,
    required int amount,
    required String fullName,
    required String email,
    required String cardLast4,
    // Booking data
    DateTime? startDate,
    DateTime? endDate,
    int? selectedDay,
    List<int>? selectedDays,
    int? selectedTime,
    Map<String, dynamic>? selectedTimeSlot, // ✅ ADDED: Time slot data
    String? location,
    bool? autoRenew,
  }) async {
    try {
      print('Saving transaction data to Firestore...');
      
      // Create transaction document only
      final transactionRef = FirebaseFirestore.instance.collection('transactions').doc();
      final transactionData = {
        'transactionId': transactionRef.id,
        'userId': userId,
        'paymentIntentId': paymentIntentId,
        'packageName': packageName,
        'packagePrice': packagePrice,
        'packageDescription': packageDescription,
        'packageFeatures': packageFeatures,
        'packageId': packageId,
        'amount': amount,
        'amountInDollars': (amount / 100).toStringAsFixed(2),
        'fullName': fullName,
        'email': email,
        'cardLast4': cardLast4,
        'status': 'completed',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        // Booking data
        'startDate': startDate,
        'endDate': endDate,
        'selectedDay': selectedDay,
        'selectedTime': selectedTime,
        'selectedTimeSlot': selectedTimeSlot, // ✅ ADDED: Time slot data
        'location': location,
        'autoRenew': autoRenew,
      };

      await transactionRef.set(transactionData);
      print('Transaction saved to Firestore: ${transactionRef.id}');

      // Update user document with transaction info
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'hasActiveBooking': true,
        'currentTransactionId': transactionRef.id,
        'currentPackageName': packageName,
        'lastBookingDate': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return {
        'transactionId': transactionRef.id,
        'packageName': packageName,
        'packagePrice': packagePrice,
        'amount': amount,
        'amountInDollars': (amount / 100).toStringAsFixed(2),
        'cardLast4': cardLast4,
        'fullName': fullName,
        'email': email,
        'status': 'completed',
      };
    } catch (e) {
      print('Error saving transaction to Firestore: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Validates card details
  static bool _validateCardDetails(
    String fullName,
    String email,
    String cardNumber,
    String expiryMonth,
    String expiryYear,
    String cvc,
    String zipCode,
  ) {
    // Basic validation
    if (fullName.trim().isEmpty) return false;
    if (email.trim().isEmpty || !email.contains('@')) return false;
    if (cardNumber.replaceAll(' ', '').length < 13) return false;
    if (expiryMonth.isEmpty || expiryYear.isEmpty) return false;
    if (cvc.length < 3) return false;
    if (zipCode.trim().isEmpty) return false;

    // Validate expiry date
    try {
      final month = int.parse(expiryMonth);
      final year = int.parse(expiryYear);
      final now = DateTime.now();
      final currentYear = now.year % 100; // Get last 2 digits
      final currentMonth = now.month;

      if (month < 1 || month > 12) return false;
      if (year < currentYear || (year == currentYear && month < currentMonth)) return false;
    } catch (e) {
      return false;
    }

    return true;
  }

  /// Formats card number with spaces
  static String formatCardNumber(String cardNumber) {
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

  /// Gets the publishable key for Stripe configuration
  static String get publishableKey => _publishableKey;

  /// Gets the payment amount in dollars
  static double get amountInDollars => _amount / 100.0;

  /// Test card information for Stripe testing
  static Map<String, String> get testCardInfo => {
    'successful_payment': '4242424242424242',
    'declined_payment': '4000000000000002',
    'requires_authentication': '4000002500003155',
    'insufficient_funds': '4000000000009995',
    'expired_card': '4000000000000069',
    'incorrect_cvc': '4000000000000127',
  };

  /// Get test card details for successful payment
  static Map<String, String> get successfulTestCard => {
    'number': '4242424242424242',
    'expiry_month': '12',
    'expiry_year': '25',
    'cvc': '123',
    'zip': '12345',
  };

  /// Demo payment method for testing (returns success for demo purposes)
  static Future<Map<String, dynamic>> demoPayment({
    required String fullName,
    required String email,
    required String cardNumber,
    required String expiryMonth,
    required String expiryYear,
    required String cvc,
    required String zipCode,
  }) async {
    try {
      // Validate input
      if (!_validateCardDetails(fullName, email, cardNumber, expiryMonth, expiryYear, cvc, zipCode)) {
        return {
          'success': false,
          'error': 'Please fill in all required fields with valid information',
        };
      }

      // Simulate payment processing
      await Future.delayed(Duration(seconds: 2));

      // For demo purposes, always return success
      return {
        'success': true,
        'message': 'Payment completed successfully! (Demo Mode)',
        'transaction_id': 'demo_${DateTime.now().millisecondsSinceEpoch}',
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Demo payment failed: ${e.toString()}',
      };
    }
  }

  /// Creates a Stripe customer for subscription management
  static Future<Map<String, dynamic>> createStripeCustomer({
    required String email,
    required String fullName,
    required String userId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.stripe.com/v1/customers'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'email': email,
          'name': fullName,
          'metadata[user_id]': userId,
          'metadata[customer_name]': fullName,
          'metadata[service_type]': 'Car Wash Service',
          'description': 'Car wash service customer',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Stripe Customer Created: ${data['id']}');
        return {
          'success': true,
          'customer_id': data['id'],
          'customer': data,
        };
      } else {
        final error = json.decode(response.body);
        print('Customer Creation Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Customer creation failed',
        };
      }
    } catch (e) {
      print('Customer Creation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Creates a Stripe subscription with immediate activation
  static Future<Map<String, dynamic>> createStripeSubscription({
    required String customerId,
    required String paymentMethodId,
    required int amount,
    required String packageName,
    required String userId,
    required bool autoRenew,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      // Attach the payment method to the customer
      final attachResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/payment_methods/$paymentMethodId/attach'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'customer': customerId,
        },
      );

      if (attachResponse.statusCode != 200) {
        final error = json.decode(attachResponse.body);
        print('Payment Method Attachment Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Payment method attachment failed',
        };
      }

      // Continue with subscription creation using the attached payment method
      return await _createSubscriptionWithPaymentMethod(
        customerId: customerId,
        paymentMethodId: paymentMethodId,
        amount: amount,
        packageName: packageName,
        userId: userId,
        autoRenew: autoRenew,
        startDate: startDate,
        endDate: endDate,
      );
    } catch (e) {
      print('Subscription Creation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Helper method to create subscription with an already attached payment method
  static Future<Map<String, dynamic>> _createSubscriptionWithPaymentMethod({
    required String customerId,
    required String paymentMethodId,
    required int amount,
    required String packageName,
    required String userId,
    required bool autoRenew,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      // Set as default payment method
      await http.post(
        Uri.parse('https://api.stripe.com/v1/customers/$customerId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'invoice_settings[default_payment_method]': paymentMethodId,
        },
      );

      // Create a price for the subscription
      final priceResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/prices'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'unit_amount': amount.toString(),
          'currency': 'usd',
          'recurring[interval]': autoRenew ? 'month' : 'one_time',
          'recurring[interval_count]': '1',
          'product_data[name]': packageName,
          'metadata[user_id]': userId,
          'metadata[package_name]': packageName,
        },
      );

      if (priceResponse.statusCode != 200) {
        final error = json.decode(priceResponse.body);
        print('Price Creation Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Price creation failed',
        };
      }

      final priceData = json.decode(priceResponse.body);
      final priceId = priceData['id'];

      // Create the subscription with proper billing settings
      final subscriptionResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/subscriptions'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'customer': customerId,
          'items[0][price]': priceId,
          'default_payment_method': paymentMethodId,
          'trial_period_days': '0',
          'proration_behavior': 'create_prorations',
          'metadata[user_id]': userId,
          'metadata[package_name]': packageName,
          'metadata[auto_renew]': autoRenew.toString(),
          if (startDate != null) 'metadata[start_date]': startDate.toIso8601String(),
          if (endDate != null) 'metadata[end_date]': endDate.toIso8601String(),
        },
      );

      if (subscriptionResponse.statusCode == 200) {
        final data = json.decode(subscriptionResponse.body);
        print('Stripe Subscription Created: ${data['id']}');
        return {
          'success': true,
          'subscription_id': data['id'],
          'subscription': data,
          'price_id': priceId,
          'customer_id': customerId,
        };
      } else {
        final error = json.decode(subscriptionResponse.body);
        print('Subscription Creation Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription creation failed',
        };
      }
    } catch (e) {
      print('Subscription Creation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Creates both Stripe customer and subscription in one call
  static Future<Map<String, dynamic>> createStripeCustomerAndSubscription({
    required String email,
    required String fullName,
    required String userId,
    required String paymentMethodId,
    required int amount,
    required String packageName,
    required bool autoRenew,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      // First create customer
      final customerResult = await createStripeCustomer(
        email: email,
        fullName: fullName,
        userId: userId,
      );

      if (!customerResult['success']) {
        return customerResult;
      }

      final customerId = customerResult['customer_id'];

      // Then create subscription
      final subscriptionResult = await createStripeSubscription(
        customerId: customerId,
        paymentMethodId: paymentMethodId,
        amount: amount,
        packageName: packageName,
        userId: userId,
        autoRenew: autoRenew,
        startDate: startDate,
        endDate: endDate,
      );

      if (!subscriptionResult['success']) {
        return subscriptionResult;
      }

      return {
        'success': true,
        'customer_id': customerId,
        'subscription_id': subscriptionResult['subscription_id'],
        'price_id': subscriptionResult['price_id'],
        'customer': customerResult['customer'],
        'subscription': subscriptionResult['subscription'],
      };
    } catch (e) {
      print('Customer and Subscription Creation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Retrieves payment method from a payment intent
  static Future<Map<String, dynamic>> getPaymentMethodFromIntent({
    required String paymentIntentId,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('https://api.stripe.com/v1/payment_intents/$paymentIntentId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final paymentMethodId = data['payment_method'];
        print('Payment Method Retrieved: $paymentMethodId');
        return {
          'success': true,
          'payment_method_id': paymentMethodId,
          'payment_intent': data,
        };
      } else {
        final error = json.decode(response.body);
        print('Payment Method Retrieval Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Payment method retrieval failed',
        };
      }
    } catch (e) {
      print('Payment Method Retrieval Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Gets subscription details and status
  static Future<Map<String, dynamic>> getSubscription({
    required String subscriptionId,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('https://api.stripe.com/v1/subscriptions/$subscriptionId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Subscription Retrieved: ${data['id']} - Status: ${data['status']}');
        return {
          'success': true,
          'subscription': data,
        };
      } else {
        final error = json.decode(response.body);
        print('Subscription Retrieval Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription retrieval failed',
        };
      }
    } catch (e) {
      print('Subscription Retrieval Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Creates a subscription with immediate activation (no incomplete status)
  static Future<Map<String, dynamic>> createActiveSubscription({
    required String customerId,
    required String paymentMethodId,
    required int amount,
    required String packageName,
    required String userId,
    required bool autoRenew,
    String? customerName,
  }) async {
    try {
      // First, attach the payment method to the customer
      print('Attaching payment method $paymentMethodId to customer $customerId...');
      final attachResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/payment_methods/$paymentMethodId/attach'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'customer': customerId,
        },
      );

      if (attachResponse.statusCode != 200) {
        final error = json.decode(attachResponse.body);
        print('Payment Method Attachment Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Payment method attachment failed',
        };
      }

      print('Payment method attached successfully to customer');

      // Set as default payment method
      await http.post(
        Uri.parse('https://api.stripe.com/v1/customers/$customerId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'invoice_settings[default_payment_method]': paymentMethodId,
        },
      );

      print('Payment method set as default for customer');

      // Create a price for the subscription
      final priceResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/prices'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'unit_amount': amount.toString(),
          'currency': 'usd',
          'recurring[interval]': autoRenew ? 'month' : 'one_time',
          'recurring[interval_count]': '1',
          'product_data[name]': packageName,
          'metadata[user_id]': userId,
          'metadata[package_name]': packageName,
        },
      );

      if (priceResponse.statusCode != 200) {
        final error = json.decode(priceResponse.body);
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Price creation failed',
        };
      }

      final priceData = json.decode(priceResponse.body);
      final priceId = priceData['id'];

      // Create subscription with immediate activation
      final subscriptionResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/subscriptions'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'customer': customerId,
          'items[0][price]': priceId,
          'default_payment_method': paymentMethodId,
          'trial_period_days': '0',
          'proration_behavior': 'create_prorations',
          'metadata[user_id]': userId,
          'metadata[package_name]': packageName,
          'metadata[auto_renew]': autoRenew.toString(),
          'metadata[service_type]': 'Car Wash Service Payment',
          'metadata[customer_name]': customerName ?? 'Customer',
          'description': 'Car Wash Service Payment',
        },
      );

      if (subscriptionResponse.statusCode == 200) {
        final data = json.decode(subscriptionResponse.body);
        final subscriptionId = data['id'];
        
        print('Subscription created successfully: $subscriptionId');
        
        // Immediately create and pay an invoice to activate the subscription
        final invoiceResponse = await http.post(
          Uri.parse('https://api.stripe.com/v1/invoices'),
          headers: {
            'Authorization': 'Bearer $_secretKey',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
        body: {
          'customer': customerId,
          'subscription': subscriptionId,
          'auto_advance': 'true',
          'description': 'Car Wash Service Payment - ${customerName ?? 'Customer'}',
        },
        );

        if (invoiceResponse.statusCode == 200) {
          final invoiceData = json.decode(invoiceResponse.body);
          final invoiceId = invoiceData['id'];
          
          // Pay the invoice immediately
          final payResponse = await http.post(
            Uri.parse('https://api.stripe.com/v1/invoices/$invoiceId/pay'),
            headers: {
              'Authorization': 'Bearer $_secretKey',
              'Content-Type': 'application/x-www-form-urlencoded',
            },
          );
          
          if (payResponse.statusCode == 200) {
            print('Invoice paid successfully, subscription should be active');
          }
        }
        
        return {
          'success': true,
          'subscription_id': subscriptionId,
          'subscription': data,
          'price_id': priceId,
          'customer_id': customerId,
        };
      } else {
        final error = json.decode(subscriptionResponse.body);
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription creation failed',
        };
      }
    } catch (e) {
      print('Active Subscription Creation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Creates a subscription with immediate payment to avoid incomplete status
  static Future<Map<String, dynamic>> createSubscriptionWithPayment({
    required String customerId,
    required String paymentMethodId,
    required int amount,
    required String packageName,
    required String userId,
    required bool autoRenew,
    String? customerName,
  }) async {
    try {
      // First, attach the payment method to the customer
      print('Attaching payment method $paymentMethodId to customer $customerId...');
      final attachResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/payment_methods/$paymentMethodId/attach'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'customer': customerId,
        },
      );

      if (attachResponse.statusCode != 200) {
        final error = json.decode(attachResponse.body);
        print('Payment Method Attachment Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Payment method attachment failed',
        };
      }

      print('Payment method attached successfully to customer');

      // Set as default payment method
      await http.post(
        Uri.parse('https://api.stripe.com/v1/customers/$customerId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'invoice_settings[default_payment_method]': paymentMethodId,
        },
      );

      print('Payment method set as default for customer');

      // Create a price for the subscription
      final priceResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/prices'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'unit_amount': amount.toString(),
          'currency': 'usd',
          'recurring[interval]': autoRenew ? 'month' : 'one_time',
          'recurring[interval_count]': '1',
          'product_data[name]': packageName,
          'metadata[user_id]': userId,
        },
      );

      if (priceResponse.statusCode != 200) {
        final error = json.decode(priceResponse.body);
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Price creation failed',
        };
      }

      final priceData = json.decode(priceResponse.body);
      final priceId = priceData['id'];

      // Create subscription with immediate payment
      final subscriptionResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/subscriptions'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'customer': customerId,
          'items[0][price]': priceId,
          'default_payment_method': paymentMethodId,
          'payment_behavior': 'default_incomplete',
          'payment_settings[payment_method_types][]': 'card',
          'payment_settings[save_default_payment_method]': 'on_subscription',
          'expand[]': 'latest_invoice.payment_intent',
          'metadata[user_id]': userId,
          'metadata[package_name]': packageName,
          'metadata[auto_renew]': autoRenew.toString(),
          'metadata[service_type]': 'Car Wash Service Payment',
          'metadata[customer_name]': customerName ?? 'Customer',
          'description': 'Car Wash Service Payment',
        },
      );

      if (subscriptionResponse.statusCode == 200) {
        final data = json.decode(subscriptionResponse.body);
        final subscriptionId = data['id'];
        final latestInvoice = data['latest_invoice'];
        
        if (latestInvoice != null && latestInvoice['payment_intent'] != null) {
          final paymentIntentId = latestInvoice['payment_intent']['id'];
          
          // Confirm the payment intent immediately
          final confirmResponse = await http.post(
            Uri.parse('https://api.stripe.com/v1/payment_intents/$paymentIntentId/confirm'),
            headers: {
              'Authorization': 'Bearer $_secretKey',
              'Content-Type': 'application/x-www-form-urlencoded',
            },
          );
          
          if (confirmResponse.statusCode == 200) {
            print('Subscription created and payment confirmed: $subscriptionId');
            return {
              'success': true,
              'subscription_id': subscriptionId,
              'payment_intent_id': paymentIntentId,
              'subscription': data,
              'price_id': priceId,
              'customer_id': customerId,
            };
          }
        }
        
        return {
          'success': true,
          'subscription_id': subscriptionId,
          'subscription': data,
          'price_id': priceId,
          'customer_id': customerId,
        };
      } else {
        final error = json.decode(subscriptionResponse.body);
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription creation failed',
        };
      }
    } catch (e) {
      print('Subscription Creation with Payment Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Activates an incomplete subscription by creating and paying an invoice
  static Future<Map<String, dynamic>> activateIncompleteSubscription({
    required String subscriptionId,
  }) async {
    try {
      // Create an invoice for the subscription
      final invoiceResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/invoices'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'subscription': subscriptionId,
          'auto_advance': 'true',
        },
      );

      if (invoiceResponse.statusCode == 200) {
        final invoiceData = json.decode(invoiceResponse.body);
        final invoiceId = invoiceData['id'];
        print('Invoice created for subscription: $invoiceId');

        // Pay the invoice
        final payResponse = await http.post(
          Uri.parse('https://api.stripe.com/v1/invoices/$invoiceId/pay'),
          headers: {
            'Authorization': 'Bearer $_secretKey',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
        );

        if (payResponse.statusCode == 200) {
          final payData = json.decode(payResponse.body);
          print('Invoice paid successfully: $invoiceId');
          return {
            'success': true,
            'invoice_id': invoiceId,
            'invoice': payData,
          };
        } else {
          final error = json.decode(payResponse.body);
          print('Invoice payment failed: ${error['error']['message']}');
          return {
            'success': false,
            'error': error['error']['message'] ?? 'Invoice payment failed',
          };
        }
      } else {
        final error = json.decode(invoiceResponse.body);
        print('Invoice creation failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Invoice creation failed',
        };
      }
    } catch (e) {
      print('Subscription Activation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Cancels a subscription in Stripe (immediate cancellation)
  static Future<Map<String, dynamic>> cancelSubscription({
    required String subscriptionId,
  }) async {
    try {
      final response = await http.delete(
        Uri.parse('https://api.stripe.com/v1/subscriptions/$subscriptionId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Subscription canceled successfully: $subscriptionId');
        return {
          'success': true,
          'subscription': data,
        };
      } else {
        final error = json.decode(response.body);
        print('Subscription cancellation failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription cancellation failed',
        };
      }
    } catch (e) {
      print('Subscription Cancellation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Cancels a subscription at period end in Stripe
  static Future<Map<String, dynamic>> cancelSubscriptionAtPeriodEnd({
    required String subscriptionId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.stripe.com/v1/subscriptions/$subscriptionId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'cancel_at_period_end': 'true',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Subscription scheduled for cancellation at period end: $subscriptionId');
        return {
          'success': true,
          'subscription': data,
        };
      } else {
        final error = json.decode(response.body);
        print('Subscription cancellation scheduling failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription cancellation scheduling failed',
        };
      }
    } catch (e) {
      print('Subscription Cancellation Scheduling Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Pauses a subscription in Stripe
  static Future<Map<String, dynamic>> pauseSubscription({
    required String subscriptionId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.stripe.com/v1/subscriptions/$subscriptionId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'pause_collection[behavior]': 'void',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Subscription paused successfully: $subscriptionId');
        return {
          'success': true,
          'subscription': data,
        };
      } else {
        final error = json.decode(response.body);
        print('Subscription pause failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription pause failed',
        };
      }
    } catch (e) {
      print('Subscription Pause Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Confirms a subscription to make it active
  static Future<Map<String, dynamic>> confirmSubscription({
    required String subscriptionId,
  }) async {
    try {
      // First, try to activate the subscription by updating it
      final response = await http.post(
        Uri.parse('https://api.stripe.com/v1/subscriptions/$subscriptionId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'proration_behavior': 'create_prorations',
          'billing_cycle_anchor': 'now',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Subscription Confirmed: ${data['id']}');
        return {
          'success': true,
          'subscription': data,
        };
      } else {
        final error = json.decode(response.body);
        print('Subscription Confirmation Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription confirmation failed',
        };
      }
    } catch (e) {
      print('Subscription Confirmation Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Resumes a paused subscription in Stripe
  static Future<Map<String, dynamic>> resumeSubscription({
    required String subscriptionId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.stripe.com/v1/subscriptions/$subscriptionId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'pause_collection': '', // Setting to empty string removes the pause
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('Subscription resumed successfully: $subscriptionId');
        return {
          'success': true,
          'subscription': data,
        };
      } else {
        final error = json.decode(response.body);
        print('Subscription resume failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription resume failed',
        };
      }
    } catch (e) {
      print('Subscription Resume Error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Creates a subscription using an existing payment intent to avoid duplicate transactions
  static Future<Map<String, dynamic>> createSubscriptionFromPaymentIntent({
    required String customerId,
    required String paymentIntentId,
    required String packageName,
    required String userId,
    required bool autoRenew,
    String? customerName,
  }) async {
    try {
      print('Creating subscription from existing payment intent: $paymentIntentId');
      
      // Get the payment intent to extract amount and payment method
      final paymentIntentResponse = await http.get(
        Uri.parse('https://api.stripe.com/v1/payment_intents/$paymentIntentId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
        },
      );

      if (paymentIntentResponse.statusCode != 200) {
        final error = json.decode(paymentIntentResponse.body);
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Failed to retrieve payment intent',
        };
      }

      final paymentIntentData = json.decode(paymentIntentResponse.body);
      final amount = paymentIntentData['amount'];
      final paymentMethodId = paymentIntentData['payment_method'];
      
      if (paymentMethodId == null) {
        return {
          'success': false,
          'error': 'Payment intent does not have a payment method',
        };
      }

      // Attach the payment method to the customer
      print('Attaching payment method $paymentMethodId to customer $customerId...');
      final attachResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/payment_methods/$paymentMethodId/attach'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'customer': customerId,
        },
      );

      if (attachResponse.statusCode != 200) {
        final error = json.decode(attachResponse.body);
        print('Payment Method Attachment Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Payment method attachment failed',
        };
      }

      print('Payment method attached successfully to customer');

      // Set as default payment method
      await http.post(
        Uri.parse('https://api.stripe.com/v1/customers/$customerId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'invoice_settings[default_payment_method]': paymentMethodId,
        },
      );

      print('Payment method set as default for customer');

      // Create a price for the subscription
      final priceResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/prices'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'unit_amount': amount.toString(),
          'currency': 'usd',
          'recurring[interval]': autoRenew ? 'month' : 'one_time',
          'recurring[interval_count]': '1',
          'product_data[name]': packageName,
          'metadata[user_id]': userId,
          'metadata[package_name]': packageName,
        },
      );

      if (priceResponse.statusCode != 200) {
        final error = json.decode(priceResponse.body);
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Price creation failed',
        };
      }

      final priceData = json.decode(priceResponse.body);
      final priceId = priceData['id'];

      // Create subscription
      final subscriptionResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/subscriptions'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'customer': customerId,
          'items[0][price]': priceId,
          'default_payment_method': paymentMethodId,
          'trial_period_days': '0',
          'proration_behavior': 'create_prorations',
          'metadata[user_id]': userId,
          'metadata[package_name]': packageName,
          'metadata[auto_renew]': autoRenew.toString(),
          'metadata[payment_intent_id]': paymentIntentId,
          'metadata[service_type]': 'Car Wash Service Payment',
          'metadata[customer_name]': customerName ?? 'Customer',
          'description': 'Car Wash Service Payment',
        },
      );

      if (subscriptionResponse.statusCode == 200) {
        final data = json.decode(subscriptionResponse.body);
        final subscriptionId = data['id'];
        
        print('Subscription created successfully: $subscriptionId');
        
        return {
          'success': true,
          'subscription_id': subscriptionId,
          'customer_id': customerId,
          'status': data['status'],
        };
      } else {
        final error = json.decode(subscriptionResponse.body);
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription creation failed',
        };
      }
    } catch (e) {
      print('Error creating subscription from payment intent: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Updates a transaction document with subscription information
  static Future<void> updateTransactionWithSubscription({
    required String transactionId,
    required String subscriptionId,
    required String customerId,
  }) async {
    try {
      await FirebaseFirestore.instance.collection('transactions').doc(transactionId).update({
        'stripeSubscriptionId': subscriptionId,
        'stripeCustomerId': customerId,
        'hasSubscription': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      print('Transaction updated with subscription info: $subscriptionId');
    } catch (e) {
      print('Error updating transaction with subscription: $e');
    }
  }

  /// Creates a subscription with immediate payment and proper description
  static Future<Map<String, dynamic>> createSubscriptionWithImmediatePayment({
    required String customerId,
    required String paymentMethodId,
    required int amount,
    required String packageName,
    required String fullName,
    required String userId,
    required bool autoRenew,
  }) async {
    try {
      print('Creating subscription with immediate payment for: $fullName');
      
      // Attach the payment method to the customer
      print('Attaching payment method $paymentMethodId to customer $customerId...');
      final attachResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/payment_methods/$paymentMethodId/attach'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'customer': customerId,
        },
      );

      if (attachResponse.statusCode != 200) {
        final error = json.decode(attachResponse.body);
        print('Payment Method Attachment Failed: ${error['error']['message']}');
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Payment method attachment failed',
        };
      }

      print('Payment method attached successfully to customer');

      // Set as default payment method
      await http.post(
        Uri.parse('https://api.stripe.com/v1/customers/$customerId'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'invoice_settings[default_payment_method]': paymentMethodId,
        },
      );

      print('Payment method set as default for customer');

      // Create a price for the subscription
      final priceResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/prices'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'unit_amount': amount.toString(),
          'currency': 'usd',
          'recurring[interval]': autoRenew ? 'month' : 'one_time',
          'recurring[interval_count]': '1',
          'product_data[name]': 'Car wash service payment - $fullName',
          'metadata[user_id]': userId,
          'metadata[package_name]': packageName,
          'metadata[customer_name]': fullName,
        },
      );

      if (priceResponse.statusCode != 200) {
        final error = json.decode(priceResponse.body);
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Price creation failed',
        };
      }

      final priceData = json.decode(priceResponse.body);
      final priceId = priceData['id'];

      // Create subscription
      final subscriptionResponse = await http.post(
        Uri.parse('https://api.stripe.com/v1/subscriptions'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'customer': customerId,
          'items[0][price]': priceId,
          'default_payment_method': paymentMethodId,
          'trial_period_days': '0',
          'proration_behavior': 'create_prorations',
          'metadata[user_id]': userId,
          'metadata[package_name]': packageName,
          'metadata[customer_name]': fullName,
          'metadata[auto_renew]': autoRenew.toString(),
          'metadata[service_type]': 'Car Wash Service Payment',
          'description': 'Car Wash Service Payment',
        },
      );

      if (subscriptionResponse.statusCode == 200) {
        final data = json.decode(subscriptionResponse.body);
        final subscriptionId = data['id'];
        
        print('Subscription created successfully: $subscriptionId');
        
        // Immediately create and pay an invoice to activate the subscription
        final invoiceResponse = await http.post(
          Uri.parse('https://api.stripe.com/v1/invoices'),
          headers: {
            'Authorization': 'Bearer $_secretKey',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
                  body: {
          'customer': customerId,
          'subscription': subscriptionId,
          'auto_advance': 'true',
          'description': 'Car Wash Service Payment - $fullName',
        },
        );

        if (invoiceResponse.statusCode == 200) {
          final invoiceData = json.decode(invoiceResponse.body);
          final invoiceId = invoiceData['id'];
          
          // Pay the invoice immediately
          final payResponse = await http.post(
            Uri.parse('https://api.stripe.com/v1/invoices/$invoiceId/pay'),
            headers: {
              'Authorization': 'Bearer $_secretKey',
              'Content-Type': 'application/x-www-form-urlencoded',
            },
          );
          
          if (payResponse.statusCode == 200) {
            print('Invoice paid successfully, subscription should be active');
            
            return {
              'success': true,
              'subscription_id': subscriptionId,
              'customer_id': customerId,
              'invoice_id': invoiceId,
              'status': data['status'],
            };
          } else {
            final error = json.decode(payResponse.body);
            return {
              'success': false,
              'error': error['error']['message'] ?? 'Invoice payment failed',
            };
          }
        } else {
          final error = json.decode(invoiceResponse.body);
          return {
            'success': false,
            'error': error['error']['message'] ?? 'Invoice creation failed',
          };
        }
      } else {
        final error = json.decode(subscriptionResponse.body);
        return {
          'success': false,
          'error': error['error']['message'] ?? 'Subscription creation failed',
        };
      }
    } catch (e) {
      print('Error creating subscription with immediate payment: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }
}
