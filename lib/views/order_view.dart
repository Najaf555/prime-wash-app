import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../widget/bottom_nav_bar.dart';
import '../widget/cleaner_bottom_nav_bar.dart';
import 'cleaner_dashboard_view.dart';
import 'home_view.dart';
import 'message_view.dart';
import 'notification_view.dart';

class OrdersView extends StatefulWidget {
  final bool isAdmin;
  const OrdersView({super.key, this.isAdmin = false});

  @override
  State<OrdersView> createState() => _OrdersViewState();
}

class _OrdersViewState extends State<OrdersView> {
  int _selectedTab = 0; // 0: Ongoing, 1: Completed
  bool _showBottomNav = true;
  String? _currentUserId;
  String? _currentUserType;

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
        setState(() {
          _currentUserId = user.uid;
        });
        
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
        title: Text('Orders', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 26.sp)),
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
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 18.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Toggle
            Container(
              width: double.infinity,
              height: 48.h,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF6F8),
                borderRadius: BorderRadius.circular(32.r),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedTab = 0),
                      child: Container(
                        height: 44.h,
                        margin: EdgeInsets.all(2.w),
                        decoration: BoxDecoration(
                          color: _selectedTab == 0 ? const Color(0xFF23A6B7) : Colors.transparent,
                          borderRadius: BorderRadius.circular(32.r),
                        ),
                        child: Center(
                          child: Text(
                            'Ongoing',
                            style: TextStyle(
                              color: _selectedTab == 0 ? Colors.white : const Color(0xFF23A6B7),
                              fontWeight: FontWeight.bold,
                              fontSize: 16.sp,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedTab = 1),
                      child: Container(
                        height: 44.h,
                        margin: EdgeInsets.all(2.w),
                        decoration: BoxDecoration(
                          color: _selectedTab == 1 ? const Color(0xFF23A6B7) : Colors.transparent,
                          borderRadius: BorderRadius.circular(32.r),
                        ),
                        child: Center(
                          child: Text(
                            'Completed',
                            style: TextStyle(
                              color: _selectedTab == 1 ? Colors.white : const Color(0xFF23A6B7),
                              fontWeight: FontWeight.bold,
                              fontSize: 16.sp,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 32.h),
            
            // Show orders for all users
            _buildOrdersList(),
                          ],
                        ),
                      ),
      bottomNavigationBar: _showBottomNav
          ? Container(
              margin: EdgeInsets.only(left: 19.w, right: 19.w, bottom: 8.h),
              child: _currentUserType == 'Cleaner' 
                ? CleanerBottomNavBar(
                    selectedIndex: 4, // Show Profile as selected since Orders is accessed from Profile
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
                        // Profile - already on orders screen accessed from profile
                      }
                    },
                  )
                : BottomNavBar(
                    selectedIndex: 3, // Show Profile as selected since Orders is accessed from Profile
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
            )
          : null,
    );
  }



  Widget _buildOrdersList() {
    if (_currentUserId == null) {
      return Expanded(
        child: Center(child: CircularProgressIndicator()),
      );
    }

    // Determine status filter based on selected tab
    final statusFilter = _selectedTab == 0 
        ? ['pending', 'assigned', 'in_progress'] 
        : ['completed'];

    return Expanded(
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('bookings')
            .where('userId', isEqualTo: _currentUserId)
            .where('status', whereIn: statusFilter)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
                            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                  Icon(Icons.error_outline, size: 64.w, color: Colors.red),
                  SizedBox(height: 16.h),
                  Text('Error loading orders', style: TextStyle(fontSize: 16.sp, color: Colors.red)),
                                SizedBox(height: 8.h),
                  Text('${snapshot.error}', style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
                ],
              ),
            );
          }

          final docs = snapshot.data?.docs ?? [];
          
          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                  Icon(Icons.work_off, size: 64.w, color: Colors.grey[400]),
                  SizedBox(height: 16.h),
                  Text(
                    _selectedTab == 0 ? 'No Ongoing Bookings' : 'No Completed Bookings',
                    style: TextStyle(fontSize: 18.sp, color: Colors.grey[600]),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    _selectedTab == 0 
                        ? 'You\'ll see your bookings here'
                        : 'Completed bookings will appear here',
                    style: TextStyle(fontSize: 14.sp, color: Colors.grey[500]),
                              ),
                            ],
                          ),
            );
          }

          // Sort documents by createdAt on client side (latest first)
          final sortedDocs = List<QueryDocumentSnapshot>.from(docs);
          sortedDocs.sort((a, b) {
            final createdAtA = (a.data() as Map<String, dynamic>?)?['createdAt'];
            final createdAtB = (b.data() as Map<String, dynamic>?)?['createdAt'];
            
            if (createdAtA == null && createdAtB == null) return 0;
            if (createdAtA == null) return 1;
            if (createdAtB == null) return -1;
            
            // Compare timestamps (descending order - latest first)
            if (createdAtA is Timestamp && createdAtB is Timestamp) {
              return createdAtB.compareTo(createdAtA);
            }
            
            return 0;
          });

          return ListView.builder(
            itemCount: sortedDocs.length,
            itemBuilder: (context, index) {
              final booking = sortedDocs[index].data() as Map<String, dynamic>;
              return _buildOrderCard(booking, sortedDocs[index].id);
            },
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> booking, String bookingId) {
    final startDate = booking['startDate'];
    final status = booking['status'] ?? 'pending';
    final customerName = booking['customerName'] ?? 'Unknown Customer';
    final vehicleTypeName = booking['vehicleTypeName'] ?? 'Car Wash Service';
    final cleaningTimeSlot = booking['cleaningTimeSlot'];

    return Container(
                    width: 377.w,
                    height: 140.h,
      margin: EdgeInsets.only(bottom: 24.h),
                    child: Container(
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF9F6),
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: Color(0xFFE86B2A), width: 1.w),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 24.r,
              backgroundColor: Color(0xFF23A6B7),
              child: Icon(Icons.person, color: Colors.white, size: 24.w),
                          ),
                          SizedBox(width: 16.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Customer name
                                SizedBox(
                                  width: 214.w,
                                  height: 19.h,
                                  child: Text(
                                    customerName, 
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp)
                                  ),
                                ),
                                SizedBox(height: 2.h),
                                
                                // Vehicle type
                                Text(vehicleTypeName, style: TextStyle(color: Colors.black54, fontSize: 9.sp)),
                                SizedBox(height: 8.h),
                                
                                // Starting date
                                Text('Starting date: ${_formatStartDate(startDate)}', style: TextStyle(color: Colors.black54, fontSize: 8.sp)),
                                
                                // Time slot
                                if (cleaningTimeSlot != null && cleaningTimeSlot is Map<String, dynamic>)
                                  Text('Time: ${_formatTimeSlot(cleaningTimeSlot)}', style: TextStyle(color: Colors.black54, fontSize: 8.sp)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              SizedBox(
                                width: 34.w,
                                height: 20.h,
                                child: Text('#${bookingId.substring(0, 8)}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.sp)),
                              ),
                              SizedBox(height: 32.h),
                              SizedBox(
                                width: 92.w,
                                height: 23.h,
                                child: ElevatedButton(
                                  onPressed: () async {
                                    setState(() => _showBottomNav = false);
                                    await showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      backgroundColor: Colors.transparent,
                                      builder: (context) => _OrderDetailsSheet(booking: booking),
                                    );
                                    setState(() => _showBottomNav = true);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF23A6B7),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18.r),
                                    ),
                                    elevation: 0,
                                    padding: EdgeInsets.zero,
                                  ),
                                  child: Text('View details', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.sp)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
    );
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'assigned':
        return 'Assigned';
      case 'in_progress':
        return 'In Progress';
      case 'completed':
        return 'Completed';
      default:
        return 'Unknown';
    }
  }

  String _formatStartDate(dynamic startDate) {
    if (startDate == null) return 'N/A';
    
    try {
      if (startDate is Timestamp) {
        final date = startDate.toDate();
        return DateFormat('dd/MM/yyyy').format(date);
      } else if (startDate is DateTime) {
        return DateFormat('dd/MM/yyyy').format(startDate);
      }
      return 'Invalid Date';
    } catch (e) {
      return 'Invalid Date';
    }
  }

  String _formatTimeSlot(Map<String, dynamic> cleaningTimeSlot) {
    final startTime = cleaningTimeSlot['startTime'];
    final endTime = cleaningTimeSlot['endTime'];
    
    if (startTime != null && endTime != null) {
      return '$startTime-$endTime';
    }
    
    return 'N/A';
  }
}

// Updated OrderDetailsSheet to show real data
class _OrderDetailsSheet extends StatefulWidget {
  final Map<String, dynamic> booking;
  const _OrderDetailsSheet({required this.booking});

  @override
  State<_OrderDetailsSheet> createState() => _OrderDetailsSheetState();
}

class _OrderDetailsSheetState extends State<_OrderDetailsSheet> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final startDate = widget.booking['startDate'];
    final status = widget.booking['status'] ?? 'unknown';
    final customerName = widget.booking['customerName'] ?? 'Unknown Customer';
    final vehicleTypeName = widget.booking['vehicleTypeName'] ?? 'Car Wash Service';
    
    return Padding(
      padding: MediaQuery.of(context).viewInsets,
      child: Center(
        child: Container(
          width: 370.w,
          margin: EdgeInsets.only(left: 8.w, right: 8.w, top: 24.h, bottom: 8.h),
          padding: EdgeInsets.symmetric(horizontal: 0.w, vertical: 0.h),
          decoration: BoxDecoration(
            color: const Color(0xFF23A6B7),
            borderRadius: BorderRadius.circular(28.r),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(height: 12.h),
                Container(
                  width: 48.w,
                  height: 5.h,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(3.r),
                  ),
                ),
                SizedBox(height: 18.h),
                Text(
                  vehicleTypeName,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 24.sp,
                  ),
                ),
                SizedBox(height: 24.h),
                
                // Show assignment details
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 18.w),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(32.r),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 12.h),
                      child: Column(
                        children: [
                          Row(
                      children: [
                              Icon(Icons.person, color: Color(0xFF23A6B7), size: 20.w),
                              SizedBox(width: 8.w),
                              Text('Customer: $customerName', style: TextStyle(color: Color(0xFF23A6B7), fontWeight: FontWeight.bold, fontSize: 16.sp)),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          Row(
                            children: [
                              Icon(Icons.calendar_today, color: Color(0xFF23A6B7), size: 20.w),
                              SizedBox(width: 8.w),
                              Text('Start Date: ${_formatStartDate(startDate)}', style: TextStyle(color: Color(0xFF23A6B7), fontWeight: FontWeight.bold, fontSize: 16.sp)),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          Row(
                            children: [
                              Icon(Icons.schedule, color: Color(0xFF23A6B7), size: 20.w),
                        SizedBox(width: 8.w),
                              Text('Status: ${_getStatusText(status)}', style: TextStyle(color: Color(0xFF23A6B7), fontWeight: FontWeight.bold, fontSize: 16.sp)),
                            ],
                          ),
                      ],
                    ),
                  ),
                  ),
                ),
                
                SizedBox(height: 32.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24.w),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52.h,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE86B2A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28.r),
                        ),
                        elevation: 0,
                      ),
                      child: Text('Close', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18.sp)),
                    ),
                  ),
                ),
                SizedBox(height: 24.h),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'assigned':
        return 'Assigned';
      case 'in_progress':
        return 'In Progress';
      case 'completed':
        return 'Completed';
      default:
        return 'Unknown';
    }
  }

  String _formatStartDate(dynamic startDate) {
    if (startDate == null) return 'N/A';
    
    try {
      if (startDate is Timestamp) {
        final date = startDate.toDate();
        return DateFormat('dd/MM/yyyy').format(date);
      } else if (startDate is DateTime) {
        return DateFormat('dd/MM/yyyy').format(startDate);
      }
      return 'Invalid Date';
    } catch (e) {
      return 'Invalid Date';
    }
  }
}
