import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class PDFService {
  static Future<Uint8List> generateSubscriptionInvoice({
    required String subscriptionId,
    required String userId,
    String? customTitle,
  }) async {
    try {
      // Fetch subscription data
      final subscriptionDoc = await FirebaseFirestore.instance
          .collection('subscriptions')
          .doc(subscriptionId)
          .get();

      if (!subscriptionDoc.exists) {
        throw Exception('Subscription not found');
      }

      final subscriptionData = subscriptionDoc.data()!;

      // Fetch user data
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();

      if (!userDoc.exists) {
        throw Exception('User not found');
      }

      final userData = userDoc.data()!;

      // Fetch transaction data
      final transactionDoc = await FirebaseFirestore.instance
          .collection('transactions')
          .doc(subscriptionData['transactionId'])
          .get();

      final transactionData = transactionDoc.exists ? transactionDoc.data()! as Map<String, dynamic> : <String, dynamic>{};

      // Generate invoice content
      final invoiceContent = _generateInvoiceHTML(
        subscriptionData: subscriptionData,
        userData: userData,
        transactionData: transactionData,
        userId: userId,
        customTitle: customTitle,
      );

      // Convert HTML to PDF bytes
      // Note: In a real implementation, you would use a proper HTML to PDF converter
      // For now, we'll return the HTML content as bytes
      return Uint8List.fromList(invoiceContent.codeUnits);
    } catch (e) {
      print('Error generating PDF invoice: $e');
      // Return a fallback invoice
      return _generateFallbackInvoice();
    }
  }

  // Helper method to format date like payment_status.dart
  static String _formatDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 
                   'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final month = months[date.month - 1];
    final day = date.day.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    final ampm = date.hour >= 12 ? 'pm' : 'am';
    
    return '$day.$month.$year - $hour:$minute $ampm';
  }

  static String _generateInvoiceHTML({
    required Map<String, dynamic> subscriptionData,
    required Map<String, dynamic> userData,
    required Map<String, dynamic> transactionData,
    required String userId,
    String? customTitle,
  }) {
    // Use the same data structure as payment_status.dart
    final transactionId = transactionData['transactionId'] ?? '#T000123B0J1';
    final packageName = transactionData['packageName'] ?? subscriptionData['packageName'] ?? '1X Cleaning Per week';
    final totalAmount = transactionData['amountInDollars']?.toString() ?? '1415';
    final amount = transactionData['amount'] != null 
        ? ((transactionData['amount'] as int) / 100).toStringAsFixed(2)
        : '1400';
    final serviceFee = '15'; // Fixed service fee like payment_status.dart
    final tax = '0'; // No tax like payment_status.dart
    final cardLast4 = transactionData['cardLast4'] ?? '225';
    final customerName = transactionData['customerName'] ?? userData['fullName'] ?? userData['email'] ?? 'John Doe';
    final createdAt = transactionData['createdAt'] != null 
        ? _formatDate(transactionData['createdAt'] as DateTime)
        : '01.Jan.2024 - 10:30 am';
    
    final invoiceNumber = 'INV-${DateTime.now().millisecondsSinceEpoch}';
    final currency = 'USD';

    return '''
      <!DOCTYPE html>
      <html>
      <head>
        <title>Payment Receipt - Prime Wash</title>
        <style>
          body { 
            font-family: 'Arial', sans-serif; 
            margin: 0; 
            padding: 0; 
            background-color: white;
            color: #333;
            line-height: 1.4;
          }
          .invoice-container {
            max-width: 500px;
            margin: 0 auto;
            background: white;
            padding: 25px;
            border: 1px solid #e0e0e0;
          }
          .header {
            text-align: center;
            border-bottom: 2px solid #E86B2A;
            padding-bottom: 15px;
            margin-bottom: 20px;
          }
          .logo {
            font-size: 24px;
            font-weight: bold;
            color: #E86B2A;
            margin-bottom: 5px;
          }
          .company-info {
            color: #666;
            font-size: 12px;
          }
          .invoice-title {
            font-size: 20px;
            font-weight: bold;
            color: #333;
            margin-top: 10px;
          }
          .section {
            margin-bottom: 20px;
          }
          .section h3 {
            color: #E86B2A;
            margin-bottom: 10px;
            font-size: 14px;
            border-bottom: 1px solid #eee;
            padding-bottom: 3px;
          }
          .info-row {
            display: flex;
            justify-content: space-between;
            margin-bottom: 6px;
            padding: 3px 0;
          }
          .label {
            font-weight: 600;
            color: #555;
            font-size: 12px;
          }
          .value {
            color: #333;
            font-size: 12px;
            text-align: right;
            max-width: 200px;
          }
          .service-box {
            background: #f8f9fa;
            padding: 15px;
            border-radius: 4px;
            border: 1px solid #e9ecef;
          }
          .total-box {
            background: #E86B2A;
            color: white;
            padding: 15px;
            border-radius: 4px;
            text-align: center;
            margin-bottom: 15px;
          }
          .total-amount {
            font-size: 22px;
            font-weight: bold;
            margin-bottom: 5px;
          }
          .total-label {
            font-size: 12px;
            opacity: 0.9;
          }
          .footer {
            text-align: center;
            margin-top: 20px;
            padding-top: 15px;
            border-top: 1px solid #eee;
            color: #666;
            font-size: 11px;
          }
        </style>
      </head>
      <body>
        <div class="invoice-container">
          <div class="header">
            <div class="logo">PRIME WASH</div>
            <div class="company-info">Professional Car Wash Services</div>
            <div class="invoice-title">Payment Receipt</div>
          </div>
          
          <div class="section">
            <h3>Invoice Details</h3>
            <div class="info-row">
              <span class="label">Invoice Number:</span>
              <span class="value">$invoiceNumber</span>
            </div>
            <div class="info-row">
              <span class="label">Date:</span>
              <span class="value">$createdAt</span>
            </div>
          </div>
          
          <div class="section">
            <h3>Booking Information</h3>
            <div class="service-box">
              <div class="info-row">
                <span class="label">Package:</span>
                <span class="value">$packageName</span>
              </div>
              <div class="info-row">
                <span class="label">Customer:</span>
                <span class="value">$customerName</span>
              </div>
              <div class="info-row">
                <span class="label">Status:</span>
                <span class="value">Active</span>
              </div>
            </div>
          </div>
          
          <div class="section">
            <h3>Transaction Details</h3>
            <div class="info-row">
              <span class="label">Transaction ID:</span>
              <span class="value">$transactionId</span>
            </div>
            <div class="info-row">
              <span class="label">Transaction Date:</span>
              <span class="value">$createdAt</span>
            </div>
            <div class="info-row">
              <span class="label">Payment Method:</span>
              <span class="value">*** *** *** $cardLast4</span>
            </div>
            <div class="info-row">
              <span class="label">Amount:</span>
              <span class="value">\$$amount</span>
            </div>
            <div class="info-row">
              <span class="label">Service Fee:</span>
              <span class="value">\$$serviceFee</span>
            </div>
            <div class="info-row">
              <span class="label">Tax:</span>
              <span class="value">\$$tax</span>
            </div>
            <div class="info-row">
              <span class="label">Total Amount:</span>
              <span class="value">\$$totalAmount</span>
            </div>
          </div>
          
          <div class="footer">
            <p>Thank you for choosing Prime Wash!</p>
            <p>support@primewash.com</p>
          </div>
        </div>
      </body>
      </html>
    ''';
  }

  static Uint8List _generateFallbackInvoice() {
    final fallbackContent = '''
      <!DOCTYPE html>
      <html>
      <head>
        <title>Payment Receipt - Prime Wash</title>
        <style>
          body { 
            font-family: Arial, sans-serif; 
            margin: 20px; 
            padding: 20px;
            background-color: white;
            color: #333;
            line-height: 1.6;
          }
          .invoice-container {
            max-width: 500px;
            margin: 0 auto;
            background: white;
            padding: 30px;
            border: 1px solid #ddd;
            text-align: center;
          }
          .header { 
            color: #E86B2A; 
            font-size: 28px; 
            font-weight: bold; 
            margin-bottom: 20px; 
            border-bottom: 2px solid #E86B2A;
            padding-bottom: 15px;
          }
          .content { 
            color: #666; 
            line-height: 1.6; 
            margin-top: 20px;
          }
          .error-message {
            background: #f8f9fa;
            padding: 20px;
            border-radius: 5px;
            margin: 20px 0;
            border: 1px solid #e9ecef;
          }
        </style>
      </head>
      <body>
        <div class="invoice-container">
          <div class="header">PRIME WASH</div>
          <div class="content">
            <h2>Payment Receipt</h2>
            <div class="error-message">
              <p><strong>Receipt generation is temporarily unavailable.</strong></p>
              <p>Please contact support for assistance.</p>
            </div>
            <p>Contact: support@primewash.com</p>
          </div>
        </div>
      </body>
      </html>
    ''';
    
    return Uint8List.fromList(fallbackContent.codeUnits);
  }

  static Future<void> saveInvoiceToFirestore({
    required String userId,
    required String subscriptionId,
    required Uint8List pdfBytes,
    required String fileName,
  }) async {
    try {
      await FirebaseFirestore.instance
          .collection('invoices')
          .add({
        'userId': userId,
        'subscriptionId': subscriptionId,
        'pdfData': pdfBytes.toList(),
        'fileName': fileName,
        'createdAt': FieldValue.serverTimestamp(),
        'type': 'subscription',
      });
    } catch (e) {
      print('Error saving invoice to Firestore: $e');
      throw Exception('Failed to save invoice: $e');
    }
  }
}
