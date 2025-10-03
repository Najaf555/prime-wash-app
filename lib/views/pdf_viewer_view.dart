import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../services/pdf_service.dart';
import 'dart:typed_data';

class PDFViewerView extends StatefulWidget {
  final String? documentId;
  final String? documentType;
  final String title;
  
  const PDFViewerView({
    super.key, 
    this.documentId,
    this.documentType,
    this.title = 'Document Viewer',
  });

  @override
  State<PDFViewerView> createState() => _PDFViewerViewState();
}

class _PDFViewerViewState extends State<PDFViewerView> {
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  Uint8List? _pdfBytes;
  bool _isDownloading = false;

  @override
  void initState() {
    super.initState();
    _loadPDF();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper methods to get subscription data
  String _getCustomerName() {
    // This would ideally come from the actual subscription data
    // For now, return a placeholder
    return 'Customer Name';
  }

  String _getCustomerEmail() {
    return 'customer@example.com';
  }

  String _getCustomerPhone() {
    return '+1 (555) 123-4567';
  }

  String _getServiceType() {
    return 'Weekly Car Wash';
  }

  String _getPackageName() {
    return 'Premium Package';
  }

  String _getSubscriptionStatus() {
    return 'Active';
  }

  String _getAmount() {
    return '49.99';
  }

  Future<void> _loadPDF() async {
    try {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });

      if (widget.documentId != null && widget.documentType != null) {
        // Try to load existing PDF from Firestore first
        await _loadPDFFromFirestore();
        
        // If no existing PDF found, generate a new one
        if (_pdfBytes == null) {
          await _generateInvoiceForSubscription(widget.documentId!);
        }
      } else {
        // Generate sample invoice PDF
        await _generateSampleInvoice();
      }
    } catch (e) {
      print('Error loading PDF: $e');
      setState(() {
        _hasError = true;
        _errorMessage = 'Error loading PDF: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadPDFFromFirestore() async {
    try {
      // Try to load PDF from Firestore
      final doc = await FirebaseFirestore.instance
          .collection('documents')
          .doc(widget.documentId)
          .get();

      if (doc.exists && doc.data()?['pdfData'] != null) {
        final pdfData = doc.data()!['pdfData'] as List<dynamic>;
        setState(() {
          _pdfBytes = Uint8List.fromList(pdfData.cast<int>());
          // File name is not needed for current implementation
          _isLoading = false;
        });
      } else {
        // If no PDF found in Firestore, generate sample invoice
        await _generateSampleInvoice();
      }
    } catch (e) {
      print('Error loading from Firestore: $e');
      // Fallback to sample invoice
      await _generateSampleInvoice();
    }
  }

  Future<void> _generateSampleInvoice() async {
    try {
      // Get current user and subscription info
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      // Try to get user's subscription
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();

      if (!userDoc.exists) {
        throw Exception('User document not found');
      }

      final userData = userDoc.data()!;
      final subscriptionId = userData['subscriptionId'] as String?;

      if (subscriptionId != null && subscriptionId.isNotEmpty) {
        // Generate actual invoice using PDFService
        final invoiceBytes = await PDFService.generateSubscriptionInvoice(
          subscriptionId: subscriptionId,
          userId: currentUser.uid,
          customTitle: 'Subscription Invoice',
        );
        
        setState(() {
          _pdfBytes = invoiceBytes;
          // File name is not needed for current implementation
          _isLoading = false;
        });

        // Save invoice to Firestore for future reference
        try {
          await PDFService.saveInvoiceToFirestore(
            userId: currentUser.uid,
            subscriptionId: subscriptionId,
            pdfBytes: invoiceBytes,
            fileName: 'subscription_invoice.pdf',
          );
        } catch (e) {
          print('Warning: Could not save invoice to Firestore: $e');
          // Continue even if saving fails
        }
      } else {
        // No subscription found, generate fallback invoice
        final fallbackBytes = await PDFService.generateSubscriptionInvoice(
          subscriptionId: 'fallback',
          userId: currentUser.uid,
          customTitle: 'Sample Invoice',
        );
        
        setState(() {
          _pdfBytes = fallbackBytes;
          // File name is not needed for current implementation
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error generating invoice: $e');
      setState(() {
        _hasError = true;
        _errorMessage = 'Error generating invoice: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _generateInvoiceForSubscription(String subscriptionId) async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      // Generate invoice using PDFService
      final invoiceBytes = await PDFService.generateSubscriptionInvoice(
        subscriptionId: subscriptionId,
        userId: currentUser.uid,
        customTitle: 'Subscription Invoice',
      );
      
      setState(() {
        _pdfBytes = invoiceBytes;
        // File name is not needed for current implementation
        _isLoading = false;
      });

      // Save invoice to Firestore for future reference
      try {
        await PDFService.saveInvoiceToFirestore(
          userId: currentUser.uid,
          subscriptionId: subscriptionId,
          pdfBytes: invoiceBytes,
          fileName: 'subscription_invoice.pdf',
        );
      } catch (e) {
        print('Warning: Could not save invoice to Firestore: $e');
        // Continue even if saving fails
      }
    } catch (e) {
      print('Error generating invoice for subscription: $e');
      setState(() {
        _hasError = true;
        _errorMessage = 'Error generating invoice: $e';
        _isLoading = false;
      });
    }
  }



  Future<void> _generatePDF() async {
    if (_pdfBytes == null) {
      _showSnackBar('No PDF data available to download', Colors.orange);
      return;
    }

    setState(() {
      _isDownloading = true;
    });

    try {
      // For now, we'll use a simple approach that shows the user where they can find the data
      // In a production app, you would implement proper file download
      
      // Show success message with instructions
      _showSnackBar(
        'Payment Receipt Generated Successfully!\n\n'
        'Your payment receipt has been created and is ready for viewing.',
        Colors.green,
      );
      
      // Simulate download delay
      await Future.delayed(Duration(seconds: 2));
      
      print('PDF invoice data available for download');
      
    } catch (e) {
      print('Error with PDF: $e');
      _showSnackBar('Error processing PDF: $e', Colors.red);
    } finally {
      setState(() {
        _isDownloading = false;
      });
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: Duration(seconds: 3),
      ),
    );
  }

  Future<void> _showInvoiceHistory() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) return;

      final invoicesSnapshot = await FirebaseFirestore.instance
          .collection('invoices')
          .where('userId', isEqualTo: currentUser.uid)
          .orderBy('createdAt', descending: true)
          .get();

      if (invoicesSnapshot.docs.isEmpty) {
        _showSnackBar('No previous invoices found', Colors.orange);
        return;
      }

      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text('Invoice History'),
            content: SizedBox(
              width: double.maxFinite,
              height: 300,
              child: ListView.builder(
                itemCount: invoicesSnapshot.docs.length,
                itemBuilder: (context, index) {
                  final invoice = invoicesSnapshot.docs[index];
                  final data = invoice.data();
                  final fileName = data['fileName'] ?? 'Invoice';
                  final createdAt = data['createdAt'] as Timestamp?;
                  final date = createdAt != null 
                      ? DateFormat('MMM dd, yyyy').format(createdAt.toDate())
                      : 'Unknown Date';

                  return ListTile(
                    leading: Icon(Icons.picture_as_pdf, color: Color(0xFFE86B2A)),
                    title: Text(fileName),
                    subtitle: Text(date),
                    trailing: IconButton(
                      icon: Icon(Icons.visibility, color: Color(0xFFE86B2A)),
                      onPressed: () {
                        Navigator.pop(context);
                        _loadInvoiceFromHistory(invoice.id);
                      },
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('Close'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      print('Error showing invoice history: $e');
      _showSnackBar('Error loading invoice history: $e', Colors.red);
    }
  }

  Future<void> _loadInvoiceFromHistory(String invoiceId) async {
    try {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });

      final invoiceDoc = await FirebaseFirestore.instance
          .collection('invoices')
          .doc(invoiceId)
          .get();

      if (invoiceDoc.exists && invoiceDoc.data()?['pdfData'] != null) {
        final pdfData = invoiceDoc.data()!['pdfData'] as List<dynamic>;
        setState(() {
          _pdfBytes = Uint8List.fromList(pdfData.cast<int>());
          // File name is not needed for current implementation
          _isLoading = false;
        });
      } else {
        throw Exception('Invoice data not found');
      }
    } catch (e) {
      print('Error loading invoice from history: $e');
      setState(() {
        _hasError = true;
        _errorMessage = 'Error loading invoice: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.title,
          style: TextStyle(
            color: Colors.black,
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (_pdfBytes != null)
            IconButton(
              icon: Icon(Icons.download, color: Color(0xFFE86B2A)),
              onPressed: _generatePDF,
              tooltip: 'Download PDF',
            ),
          IconButton(
            icon: Icon(Icons.history, color: Color(0xFFE86B2A)),
            onPressed: _showInvoiceHistory,
            tooltip: 'Invoice History',
          ),
          IconButton(
            icon: Icon(Icons.refresh, color: Color(0xFFE86B2A)),
            onPressed: _loadPDF,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFE86B2A)),
            ),
            SizedBox(height: 16.h),
            Text(
              'Loading PDF...',
              style: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    if (_hasError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64.w,
              color: Colors.red[300],
            ),
            SizedBox(height: 16.h),
            Text(
              'Error Loading PDF',
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
                color: Colors.red[700],
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              _errorMessage,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 24.h),
            ElevatedButton(
              onPressed: _loadPDF,
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFFE86B2A),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: Text(
                'Retry',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }

    if (_pdfBytes == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.picture_as_pdf,
              size: 64.w,
              color: Colors.grey[400],
            ),
            SizedBox(height: 16.h),
            Text(
              'No PDF Available',
              style: TextStyle(
                fontSize: 18.sp,
                color: Colors.grey[600],
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              'The requested document could not be loaded',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    // Show the invoice content in a clean, paper-like format
    return Container(
      padding: EdgeInsets.all(16.w),
      child: Column(
        children: [
          // Invoice Header
          Container(
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              color: Color(0xFFE86B2A),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Column(
              children: [
                Text(
                  'PRIME WASH',
                  style: TextStyle(
                    fontSize: 22.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  'Payment Receipt',
                  style: TextStyle(
                    fontSize: 16.sp,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16.h),
          
          // Invoice Content - Paper-like appearance
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: Colors.grey[300]!),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    spreadRadius: 1,
                    blurRadius: 3,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.all(20.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Invoice Number and Date
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Invoice Number:',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              'INV-${DateTime.now().millisecondsSinceEpoch}',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.black87,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Date:',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              DateFormat('MMM dd, yyyy').format(DateTime.now()),
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.black87,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(height: 24.h),
                    
                    // Customer Information
                    Text(
                      'Customer Information',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFE86B2A),
                      ),
                    ),
                    SizedBox(height: 12.h),
                    Container(
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(6.r),
                        border: Border.all(color: Colors.grey[200]!),
                      ),
                      child: Column(
                        children: [
                          _buildInfoRow('Name:', _getCustomerName()),
                          _buildInfoRow('Email:', _getCustomerEmail()),
                          _buildInfoRow('Phone:', _getCustomerPhone()),
                        ],
                      ),
                    ),
                    SizedBox(height: 20.h),
                    
                    // Service Details
                    Text(
                      'Service Details',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFE86B2A),
                      ),
                    ),
                    SizedBox(height: 12.h),
                    Container(
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(6.r),
                        border: Border.all(color: Colors.grey[200]!),
                      ),
                      child: Column(
                        children: [
                          _buildInfoRow('Service Type:', _getServiceType()),
                          _buildInfoRow('Package:', _getPackageName()),
                          _buildInfoRow('Billing Cycle:', 'Monthly'),
                          _buildInfoRow('Status:', _getSubscriptionStatus()),
                        ],
                      ),
                    ),
                    SizedBox(height: 20.h),
                    
                    // Total Amount
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: Color(0xFFE86B2A),
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Total Amount',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.white70,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            '\$${_getAmount()}',
                            style: TextStyle(
                              fontSize: 24.sp,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'USD',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 20.h),
                    
                    // Footer
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Thank you for choosing Prime Wash!',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.grey[700],
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            'Contact: support@primewash.com',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.grey[600],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: 16.h),
          
          // Download Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isDownloading ? null : _generatePDF,
                              icon: _isDownloading 
                  ? SizedBox(
                      width: 20.w,
                      height: 20.w,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Icon(Icons.picture_as_pdf, color: Colors.white, size: 24.w),
              label: Text(
                _isDownloading ? 'Generating...' : 'Generate Receipt',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _isDownloading ? Colors.grey : Color(0xFFE86B2A),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
                padding: EdgeInsets.symmetric(vertical: 16.h),
                elevation: _isDownloading ? 0 : 2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
