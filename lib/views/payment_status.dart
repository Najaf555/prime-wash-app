import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'home_view.dart';

class PaymentStatusView extends StatelessWidget {
  final bool isAdmin;
  final Map<String, dynamic>? transactionData;
  final String? packageName;
  final String? customerName;
  final DateTime? transactionDate;
  final String? totalCost;
  
  const PaymentStatusView({
    super.key, 
    this.isAdmin = false,
    this.transactionData,
    this.packageName,
    this.customerName,
    this.transactionDate,
    this.totalCost,
  });

  @override
  Widget build(BuildContext context) {
    // Use passed parameters if available, otherwise fall back to transaction data, then defaults
    final transactionId = transactionData?['transactionId'] ?? '#T000123B0J1';
    final displayPackageName = packageName ?? transactionData?['packageName'] ?? '1X Cleaning Per week';
    final totalAmount = totalCost ?? transactionData?['amountInDollars']?.toString() ?? '1415';
    final amount = transactionData?['amount'] != null 
        ? ((transactionData!['amount'] as int) / 100).toStringAsFixed(2)
        : '1400';
    final serviceFee = '15'; // Fixed service fee
    final tax = '0'; // No tax
    final cardLast4 = transactionData?['cardLast4'] ?? '225';
    final displayCustomerName = customerName ?? transactionData?['customerName'] ?? 'John Doe';
    final displayTransactionDate = transactionDate ?? transactionData?['createdAt'] ?? DateTime.now();
    final formattedDate = displayTransactionDate is DateTime 
        ? _formatDate(displayTransactionDate)
        : '01.Jan.2024 - 10:30 am';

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
        title: Text('Payment Status', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18.sp)),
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
          padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 40.h), // Add extra bottom padding
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(height: 16.h),
              // Payment successful image
              Center(
                child: Image.asset(
                  'assets/images/paymentsuccessful.png',
                  width: 120.w,
                  height: 120.h,
                  fit: BoxFit.contain,
                ),
              ),
              SizedBox(height: 18.h),
              Text('Payment successful', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp)),
              SizedBox(height: 6.h),
              Text('Your car Cleaning Booking has been successfully', style: TextStyle(color: Colors.black54, fontSize: 14.sp)),
              SizedBox(height: 18.h),
              // Booking information card
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(color: Colors.black12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Booking information', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp)),
                    SizedBox(height: 10.h),
                    Divider(thickness: 1.h, color: Colors.black12),
                    _InfoRow(label: 'Package', value: displayPackageName),
                    _InfoRow(label: 'Customer', value: displayCustomerName),
                    _InfoRow(label: 'Status', value: 'Active'),
                  ],
                ),
              ),
              SizedBox(height: 18.h),
              // Transaction detail
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Transaction  detail', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp)),
              ),
              SizedBox(height: 10.h),
              _InfoRow(label: 'Transaction ID', value: transactionId, valueStyle: TextStyle(fontWeight: FontWeight.bold)),
              _InfoRow(label: 'Transaction Date', value: formattedDate),
              _InfoRow(
                label: 'Payment  Method',
                valueWidget: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset('assets/images/mastercard.png', width: 28.w, height: 18.h),
                    SizedBox(width: 6.w),
                    Text('*** *** *** $cardLast4', style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              SizedBox(height: 6.h),
              Divider(thickness: 1.h, color: Colors.black12),
              SizedBox(height: 6.h),
              _InfoRow(label: 'Amount', value: ' \$$amount'),
              _InfoRow(label: 'Service fee', value: ' \$$serviceFee'),
              _InfoRow(label: 'Tax', value: ' \$$tax'),
              Divider(thickness: 1.h, color: Colors.black12),
              _InfoRow(label: 'Total amount', value: ' \$$totalAmount', valueStyle: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
              SizedBox(height: 18.h),
              // Download and Share buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Color(0xFFE86B2A)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22.r)),
                        backgroundColor: const Color(0xFFFFF3E6),
                      ),
                      icon: Icon(Icons.download, color: Color(0xFFE86B2A)),
                      label: Text('Download Receipt', style: TextStyle(color: Color(0xFFE86B2A), fontWeight: FontWeight.bold)),
                      onPressed: () {},
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Color(0xFFE86B2A)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22.r)),
                        backgroundColor: const Color(0xFFFFF3E6),
                      ),
                      icon: Icon(Icons.share, color: Color(0xFFE86B2A)),
                      label: Text('Share Your Receipt', style: TextStyle(color: Color(0xFFE86B2A), fontWeight: FontWeight.bold)),
                      onPressed: () {},
                    ),
                  ),
                ],
              ),
              SizedBox(height: 18.h),
              // Back to Home button
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFFE86B2A),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
                  ),
                  onPressed: () {
                    // Navigate to home view and clear the navigation stack
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(
                        builder: (context) => HomeView(isAdmin: isAdmin),
                      ),
                      (route) => false, // This removes all previous routes
                    );
                  },
                  child: Text('Back to Home', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ),
              SizedBox(height: 18.h),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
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
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Widget? valueWidget;
  final TextStyle? valueStyle;
  const _InfoRow({required this.label, this.value = '', this.valueWidget, this.valueStyle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: Colors.black54, fontSize: 14.sp)),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: valueWidget ??
                Text(
                  value,
                  style: valueStyle ?? TextStyle(color: Colors.black, fontSize: 14.sp),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                ),
          ),
        ],
      ),
    );
  }
}
