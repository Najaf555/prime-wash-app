import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../widget/bottom_nav_bar.dart';
import 'message_view.dart';
import 'notification_view.dart';
import 'user_profile.dart';
import 'dashboard_view.dart';

class InventoryView extends StatefulWidget {
  const InventoryView({super.key});

  @override
  State<InventoryView> createState() => _InventoryViewState();
}

class _InventoryViewState extends State<InventoryView> {
  bool _showBottomNav = true;

  void _showPurchaseSheet(String item, String stock) {
    setState(() {
      _showBottomNav = false;
    });
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _InventoryPurchaseSheet(item: item, stock: stock),
    ).whenComplete(() {
      setState(() {
        _showBottomNav = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: Colors.black, size: 20.sp),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Inventory',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18.sp),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 16.h),
                  _buildInventoryRecordCard(),
                  SizedBox(height: 24.h),
                  _buildInventoryList(),
                  SizedBox(height: 24.h),
                  _buildPurchaseHistory(),
                  SizedBox(height: 80.h),
                ],
              ),
            ),
          ),
          if (_showBottomNav)
            Positioned(
              left: 19.w,
              right: 19.w,
              bottom: 8.h,
              child: BottomNavBar(
                selectedIndex: -1, // No item selected
                onItemTapped: (index) {
                  if (index == 0) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (context) => const DashboardView(selectedIndex: 0, isAdmin: true)),
                    );
                  } else if (index == 1) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (context) => const MessageView()),
                    );
                  } else if (index == 2) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (context) => const NotificationView()),
                    );
                  } else if (index == 3) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (context) => const UserProfileView()),
                    );
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInventoryRecordCard() {
    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20.r),
        gradient: const LinearGradient(
          colors: [Color(0xFF23A6B7), Color(0xFFE86B2A)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Inventory Record',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18.sp),
          ),
          SizedBox(height: 4.h),
          Text(
            'Here is the complete inventory record of the month.',
            style: TextStyle(color: Colors.white70, fontSize: 12.sp),
          ),
          SizedBox(height: 16.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildStatColumn('45', 'Instock Items'),
              _buildStatColumn('10', 'Out of stock items'),
              _buildStatColumn('56', 'Total Items'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 24.sp),
        ),
        SizedBox(height: 4.h),
        Text(
          label,
          style: TextStyle(color: Colors.white70, fontSize: 12.sp),
        ),
      ],
    );
  }

  Widget _buildInventoryList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Inventory List',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp),
        ),
        SizedBox(height: 12.h),
        _buildInventoryListHeader(),
        SizedBox(height: 8.h),
        ...List.generate(
          8,
              (index) => _buildInventoryListItem('Cleaner', '24'),
        ),
      ],
    );
  }

  Widget _buildInventoryListHeader() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8.w),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text('Items', style: TextStyle(color: Colors.grey, fontSize: 14.sp))),
          Expanded(flex: 2, child: Text('In stock', style: TextStyle(color: Colors.grey, fontSize: 14.sp))),
          Expanded(flex: 1, child: Text('Add', style: TextStyle(color: Colors.grey, fontSize: 14.sp), textAlign: TextAlign.right)),
        ],
      ),
    );
  }

  Widget _buildInventoryListItem(String item, String stock) {
    return GestureDetector(
      onTap: () => _showPurchaseSheet(item, stock),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 8.w),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(flex: 3, child: Text(item, style: TextStyle(fontSize: 14.sp))),
                Expanded(flex: 2, child: Text(stock, style: TextStyle(fontSize: 14.sp))),
                Expanded(
                  flex: 1,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Icon(Icons.add_circle_outline, color: Colors.orange, size: 22.sp),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            Divider(height: 1.h, color: Colors.grey.shade200),
          ],
        ),
      ),
    );
  }

  Widget _buildPurchaseHistory() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Purchase History',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp),
        ),
        SizedBox(height: 12.h),
        _buildPurchaseHistoryItem(
          icon: Icons.shopping_bag,
          color: Colors.red,
          product: 'Product 1',
          price: '+\$1200',
          priceColor: Colors.blue,
        ),
        SizedBox(height: 12.h),
        _buildPurchaseHistoryItem(
          icon: Icons.settings,
          color: Colors.blue,
          product: 'Product 2',
          price: '-\$480',
          priceColor: Colors.red,
        ),
      ],
    );
  }

  Widget _buildPurchaseHistoryItem({
    required IconData icon,
    required Color color,
    required String product,
    required String price,
    required Color priceColor,
  }) {
    return Row(
      children: [
        Container(
          width: 48.w,
          height: 48.h,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Icon(icon, color: color, size: 24.sp),
        ),
        SizedBox(width: 12.w),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              product,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp),
            ),
          ],
        ),
        const Spacer(),
        Text(
          price,
          style: TextStyle(
            color: priceColor,
            fontWeight: FontWeight.bold,
            fontSize: 16.sp,
          ),
        ),
      ],
    );
  }
}

class _InventoryPurchaseSheet extends StatelessWidget {
  final String item;
  final String stock;

  const _InventoryPurchaseSheet({required this.item, required this.stock});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 8.w, vertical: 24.h),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Orange Header
            Container(
              padding: EdgeInsets.fromLTRB(24.w, 16.h, 24.w, 12.h),
              decoration: BoxDecoration(
                color: const Color(0xFFE86B2A),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(28.r),
                  topRight: Radius.circular(28.r),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 48.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Inventory Purchase',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18.sp,
                    ),
                  ),
                ],
              ),
            ),
            // Teal Body
            Container(
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
              decoration: BoxDecoration(
                color: const Color(0xFF23A6B7),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(28.r),
                  bottomRight: Radius.circular(28.r),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(item, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18.sp)),
                      Text(stock, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18.sp)),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.',
                    style: TextStyle(color: Colors.white70, fontSize: 14.sp),
                  ),
                  SizedBox(height: 24.h),
                  SizedBox(
                    width: double.infinity,
                    height: 48.h,
                    child: ElevatedButton(
                      onPressed: () {},
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE86B2A),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
                      ),
                      child: Text('Purchase', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16.sp)),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  SizedBox(
                    width: double.infinity,
                    height: 48.h,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: const Color(0xFFE86B2A), width: 2.w),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
                      ),
                      child: Text('Cancel', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16.sp)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
