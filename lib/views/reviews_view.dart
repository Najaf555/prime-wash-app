import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../widget/bottom_nav_bar.dart';
import 'message_view.dart';
import 'user_profile.dart';
import 'dashboard_view.dart';

class ReviewsView extends StatelessWidget {
  const ReviewsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black, size: 20.sp),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Reviews', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w500, fontSize: 18.sp)),
        centerTitle: true,
      ),
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 8.h),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('4.4', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 32.sp)),
                    SizedBox(height: 2.h),
                    Row(
                      children: List.generate(5, (i) => Icon(Icons.star, color: i < 4 ? Color(0xFFFFC107) : Color(0xFFE0E0E0), size: 20.sp)),
                    ),
                    SizedBox(height: 2.h),
                    Text('Based on 532 review', style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
                  ],
                ),
                SizedBox(width: 24.w),
                Expanded(
                  child: Column(
                    children: [
                      _barRow(5, 4, 0.7),
                      _barRow(4, 3, 0.5),
                      _barRow(3, 2, 0.2),
                      _barRow(2, 1, 0.1),
                      _barRow(1, 0, 0.05),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 16.h),
            Expanded(
              child: ListView(
                    padding: EdgeInsets.only(bottom: 80.h),
                children: [
                  _reviewItem(
                    rating: 4.4,
                    date: '27/06/2022',
                    text: 'Lorem ipsum dolor sit amet, adipiscing elit. Sed at gravida nulla tempor, neque. Duis quam ut netus donec enim vitae ac diam.',
                    user: 'Carter Botosh',
                    image: true,
                  ),
                  _reviewItem(
                    rating: 4.2,
                    date: '23/06/2022',
                    text: 'Lorem ipsum dolor sit amet, adipiscing elit. Sed at gravida nulla tempor, neque. Duis quam ut netus donec enim vitae ac diam.',
                    user: 'Jaxson Septimus',
                  ),
                  _reviewItem(
                    rating: 4.1,
                    date: '22/06/2022',
                    text: 'Lorem ipsum dolor sit amet, adipiscing elit. Sed at gravida nulla tempor, neque. Duis quam ut netus donec enim vitae ac diam.',
                    user: 'Carla Press',
                  ),
                ],
              ),
            ),
          ],
        ),
          ),
          Positioned(
            left: 19.w,
            right: 19.w,
            bottom: 8.h,
            child: BottomNavBar(
              selectedIndex: 2,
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
                  // Already on reviews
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

  Widget _barRow(int star, int index, double percent) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2.h),
      child: Row(
        children: [
          Text('$star', style: TextStyle(fontSize: 12.sp)),
          SizedBox(width: 4.w),
          Icon(Icons.star, color: Color(0xFFFFC107), size: 14.sp),
          SizedBox(width: 4.w),
          Expanded(
            child: Stack(
              children: [
                Container(
                  height: 8.h,
                  decoration: BoxDecoration(
                    color: Color(0xFFE0E0E0),
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: percent,
                  child: Container(
                    height: 8.h,
                    decoration: BoxDecoration(
                      color: Color(0xFF23A6B7),
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviewItem({required double rating, required String date, required String text, required String user, bool image = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 18.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.star, color: Color(0xFFFFC107), size: 16.sp),
              SizedBox(width: 4.w),
              Text(rating.toStringAsFixed(1), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp)),
              SizedBox(width: 12.w),
              Text(date, style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
              Spacer(),
              Icon(Icons.more_horiz, color: Colors.black54, size: 20.sp),
            ],
          ),
          SizedBox(height: 6.h),
          Text(text, style: TextStyle(fontSize: 13.sp)),
          SizedBox(height: 8.h),
          if (image)
            Container(
              width: double.infinity,
              height: 60.h,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
          if (image) SizedBox(height: 8.h),
          Text(user, style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
        ],
      ),
    );
  }
}

