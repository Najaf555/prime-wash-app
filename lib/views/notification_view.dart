import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../widget/bottom_nav_bar.dart';
import 'home_view.dart';
import 'message_view.dart';
import 'user_profile.dart';
import 'dashboard_view.dart';

class NotificationView extends StatelessWidget {
  final bool isAdmin;
  const NotificationView({super.key, this.isAdmin = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Padding(
          padding: EdgeInsets.only(left: 12.w),
          child: GestureDetector(
            onTap: () {
              print('Back arrow tapped - navigating to previous screen');
              Navigator.pop(context);
            },
            child: Container(
              width: 44.w,
              height: 44.h,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Color(0xFFE86B2A), width: 1.5.w),
                color: Colors.white,
              ),
              child: Center(
                child: Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFFE86B2A), size: 22.sp),
              ),
            ),
          ),
        ),
        title: Text('Notification', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 22.sp)),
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
      body: Stack(
        children: [
          Center(
            child: Image.asset(
              'assets/images/illustration.png',
              width: 220.w,
              height: 220.h,
              fit: BoxFit.contain,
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
                  if (isAdmin) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => DashboardView(selectedIndex: 0, isAdmin: true)),
                      (route) => false,
                    );
                  } else {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => const HomeView(isAdmin: false)),
                      (route) => false,
                    );
                  }
                } else if (index == 1) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => MessageView(isAdmin: isAdmin)),
                  );
                } else if (index == 3) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => UserProfileView(isAdmin: isAdmin)),
                  );
                }
                // Already on notification for index == 2
              },
            ),
          ),
        ],
      ),
    );
  }
}
