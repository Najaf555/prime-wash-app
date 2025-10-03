import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../widget/bottom_nav_bar.dart';
import '../widget/cleaner_bottom_nav_bar.dart';
import 'cleaner_dashboard_view.dart';
import 'home_view.dart';
import 'message_view.dart';
import 'notification_view.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LanguageView extends StatefulWidget {
  final bool isAdmin;
  const LanguageView({super.key, this.isAdmin = false});

  @override
  State<LanguageView> createState() => _LanguageViewState();
}

class _LanguageViewState extends State<LanguageView> {
  int _selectedIndex = 0;
  String? _currentUserType;
  final List<String> _languages = [
    'English',
    'French',
    'Spanish',
  ];

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
  }

  /// Get current user information
  Future<void> _getCurrentUser() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Get user type from Firestore
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        
        if (userDoc.exists) {
          final userData = userDoc.data();
          setState(() {
            _currentUserType = userData?['userType'] ?? 'user';
          });
        }
      }
    } catch (e) {
      print('Error getting current user: $e');
    }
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
                border: Border.all(color: Color(0xFFE86B2A), width: 1.5.w),
                color: Colors.white,
              ),
              child: Center(
                child: Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFFE86B2A), size: 22.sp),
              ),
            ),
          ),
        ),
        title: Text('Language', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 22.sp)),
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
          ListView.separated(
            padding: EdgeInsets.only(top: 32.h, left: 24.w, right: 24.w, bottom: 80.h),
            itemCount: _languages.length,
            separatorBuilder: (_, __) => SizedBox(height: 16.h),
            itemBuilder: (context, index) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_languages[index], style: TextStyle(fontSize: 16.sp)),
                  Radio<int>(
                    value: index,
                    groupValue: _selectedIndex,
                    onChanged: (val) {
                      setState(() => _selectedIndex = val!);
                    },
                    activeColor: Color(0xFFE86B2A),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ],
              );
            },
          ),
          // Show appropriate bottom navigation bar based on user type
          Positioned(
            left: 19.w,
            right: 19.w,
            bottom: 8.h,
            child: _currentUserType == 'Cleaner' 
              ? CleanerBottomNavBar(
                  selectedIndex: 4, // Show Profile as selected since Language is accessed from Profile
                  onItemTapped: (index) {
                    if (index == 0) {
                      // Home/Dashboard for cleaner
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 0)),
                      );
                    } else if (index == 1) {
                      // Jobs
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 1)),
                      );
                    } else if (index == 2) {
                      // Messages
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 2)),
                      );
                    } else if (index == 3) {
                      // Inventory
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => CleanerDashboardView(selectedIndex: 3)),
                      );
                    } else if (index == 4) {
                      // Profile - already on language screen accessed from profile
                    }
                  },
                )
              : BottomNavBar(
                  selectedIndex: 3, // Show Profile as selected since Language is accessed from Profile
                  onItemTapped: (index) {
                    if (index == 0) {
                      // Home for regular users
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (context) => const HomeView(isAdmin: false)),
                        (route) => false,
                      );
                    } else if (index == 1) {
                      // Messages
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => MessageView(isAdmin: false)),
                      );
                    } else if (index == 2) {
                      // Notifications
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => NotificationView(isAdmin: false)),
                      );
                    } else if (index == 3) {
                      // Profile - already on profile section
                    }
                  },
                ),
          ),
        ],
      ),
    );
  }
}
