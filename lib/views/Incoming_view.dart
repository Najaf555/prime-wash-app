import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../widget/cleaner_bottom_nav_bar.dart';
import 'message_view.dart';
import 'user_profile.dart';
import 'cleaner_dashboard_view.dart';
import 'ongoing_process.dart';
import 'inventory_view.dart';

class IncomingView extends StatefulWidget {
  final bool isAdmin;
  final Map<String, dynamic>? taskData;
  const IncomingView({super.key, this.isAdmin = false, this.taskData});

  @override
  State<IncomingView> createState() => _IncomingViewState();
}

class _IncomingViewState extends State<IncomingView> {
  // Bottom navigation for cleaner
  int _bottomNavSelectedIndex = 1; // Jobs tab selected (index 1)

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF444750), size: 18.sp),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Incoming Task',
          style: TextStyle(
            color: Color(0xFF444750),
            fontWeight: FontWeight.w500,
            fontSize: 20.sp,
          ),
        ),
        centerTitle: true,
      ),
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned.fill(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 80.h), // Add bottom padding for nav bar
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 8.h),
                  Text(
                    'Description',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    _getTaskDescription(),
                    style: TextStyle(fontSize: 12.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Location',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    _getTaskLocation(),
                    style: TextStyle(fontSize: 12.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    'Any Damage',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    'None',
                    style: TextStyle(fontSize: 12.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    'Extra Services',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    'Polishing',
                    style: TextStyle(fontSize: 12.sp, color: Color(0xFF444750)),
                  ),
                  SizedBox(height: 32.h),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44.h,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Color(0xFFF06627),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => OngoingProcessView(isAdmin: widget.isAdmin)),
                              );
                            },
                            child: Text(
                              'Reject',
                              style: TextStyle(fontSize: 14.sp, color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: SizedBox(
                          height: 44.h,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Color(0xFF23A6B7),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => OngoingProcessView(
                                    isAdmin: widget.isAdmin,
                                    taskDescription: _getTaskDescription(),
                                    taskLocation: _getTaskLocation(),
                                    taskData: widget.taskData,
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              'Accept',
                              style: TextStyle(fontSize: 14.sp, color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16.h),
                ],
              ),
            ),
          ),
          Positioned(
            left: 19.w,
            right: 19.w,
            bottom: 8.h,
            child: CleanerBottomNavBar(
              selectedIndex: _bottomNavSelectedIndex,
              onItemTapped: _navigateToCleanerScreen,
            ),
          ),
        ],
      ),
    );
  }

  /// Handle cleaner bottom navigation bar item taps
  void _navigateToCleanerScreen(int index) {
    if (index == _bottomNavSelectedIndex) return; // Already on this screen
    
    Widget? destination;
    
    switch (index) {
      case 0: // Dashboard
        destination = const CleanerDashboardView();
        break;
      case 1: // Jobs - Current screen (incoming view is part of jobs flow)
        return; // Stay on current screen as it's part of jobs flow
      case 2: // Messages
        destination = const MessageView();
        break;
      case 3: // Inventory
        destination = const InventoryView();
        break;
      case 4: // Profile
        destination = const UserProfileView(isCleaner: true);
        break;
    }
    
    if (destination != null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => destination!),
      );
    }
  }





  /// Get task description with weekly cleaning frequency
  String _getTaskDescription() {
    if (widget.taskData == null) {
      return '2x Cleaning Per Week Evening 5pm - 10 Small car'; // Default fallback
    }

    try {
      final subscriptionData = widget.taskData!['subscriptionData'] as Map<String, dynamic>?;
      final taskDataInfo = widget.taskData!['taskData'] as Map<String, dynamic>?;
      
      if (subscriptionData == null) return 'Task details not available';
      
      // Get wash days and calculate frequency
      final washDays = subscriptionData['wash_days'] as List<dynamic>?;
      final frequency = washDays?.length ?? 1;
      
      // Get package name and time slot
      final packageName = subscriptionData['packageName'] ?? 'Unknown Package';
      final timeSlot = subscriptionData['cleaningTimeSlot'] ?? 'No time set';
      
      // Format the description
      return '${frequency}x Cleaning Per Week $timeSlot $packageName';
    } catch (e) {
      print('Error formatting task description: $e');
      return 'Task details not available';
    }
  }

  /// Get task location
  String _getTaskLocation() {
    if (widget.taskData == null) {
      return 'Dubai car parking 7242'; // Default fallback
    }

    try {
      final subscriptionData = widget.taskData!['subscriptionData'] as Map<String, dynamic>?;
      
      if (subscriptionData == null) return 'Location not available';
      
      final location = subscriptionData['location'] ?? 'No location specified';
      return location;
    } catch (e) {
      print('Error getting task location: $e');
      return 'Location not available';
    }
  }
}

